import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

// Lock screen and Dynamic Island for a night out. Colours from the brief (section 5).
// No red (that's for emergency and help only), and nothing that pushes another drink:
// once the plan is reached, + Water is the main button and + Drink goes plain grey.
private enum Palette {
    static let charcoal = Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1C / 255)
    static let card = Color(red: 0x26 / 255, green: 0x26 / 255, blue: 0x28 / 255)
    static let raised = Color(red: 0x35 / 255, green: 0x35 / 255, blue: 0x38 / 255)
    static let mint = Color(red: 0x6E / 255, green: 0xE7 / 255, blue: 0xC1 / 255)
    static let sky = Color(red: 0x5C / 255, green: 0xC8 / 255, blue: 0xF5 / 255)
    static let orange = Color(red: 0xFF / 255, green: 0x8A / 255, blue: 0x3D / 255)
    static let muted = Color(red: 0x9A / 255, green: 0x9A / 255, blue: 0xA0 / 255)
    static let soft = Color(red: 0xD0 / 255, green: 0xD0 / 255, blue: 0xD5 / 255)
}

private extension PaceyActivityAttributes.ContentState {
    /// Water first: the plan is reached, or it's past last call / home by.
    var waterOnly: Bool { planReached || waterNext }
    /// The next drink time, only while it's still ahead.
    var upcoming: Date? { nextDrinkAt.flatMap { $0 > Date() ? $0 : nil } }
    var countText: String { "\(drinks) of \(plan)" }
    var accent: Color { planReached ? Palette.orange : Palette.mint }
    var statusText: String {
        if planReached { return "You've reached your plan" }
        if waterNext { return "Water from here" }
        return upcoming == nil ? "On pace" : "Next drink"
    }
    var a11ySummary: String {
        var t = "\(drinks) of \(plan) drinks, \(water) water. "
        if planReached { t += "You've reached your plan. Switch to water from here." }
        else if waterNext { t += "Water from here." }
        else if let next = upcoming { t += "Next drink at \(next.formatted(date: .omitted, time: .shortened))." }
        else { t += "On pace." }
        return t
    }
}

struct PaceyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PaceyActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(Palette.charcoal)
                .activitySystemActionForegroundColor(Palette.mint)
        } dynamicIsland: { context in
            let s = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(s.countText).font(.title3.weight(.bold)).foregroundStyle(s.accent)
                        Text("drinks").font(.caption).foregroundStyle(Palette.muted)
                    }
                    .accessibilityElement(children: .combine)
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    StatusView(state: s, alignment: .trailing).padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 8) {
                        if let logged = s.lastLogged { LoggedRow(text: logged) }
                        ButtonsRow(state: s)
                    }
                }
            } compactLeading: {
                Text("\(s.drinks)/\(s.plan)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(s.accent)
                    .accessibilityLabel(s.a11ySummary)
            } compactTrailing: {
                CompactStatus(state: s)
            } minimal: {
                Text("\(s.drinks)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(s.accent)
                    .accessibilityLabel(s.a11ySummary)
            }
            .keylineTint(Palette.mint)
        }
    }
}

private struct LockScreenView: View {
    let state: PaceyActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Pacey").font(.caption.weight(.semibold)).foregroundStyle(Palette.mint)
                    Text(state.countText)
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                    + Text(" drinks").font(.subheadline).foregroundStyle(Palette.muted)
                }
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                StatusView(state: state, alignment: .trailing)
            }
            if state.planReached {
                Text("Switch to water from here.").font(.footnote).foregroundStyle(Palette.soft)
            }
            if let logged = state.lastLogged { LoggedRow(text: logged) }
            ButtonsRow(state: state)
        }
        .padding(14)
    }
}

/// "Next drink 22:15 · 12:34", "On pace", or the plan / water wording.
private struct StatusView: View {
    let state: PaceyActivityAttributes.ContentState
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 2) {
            Text(state.statusText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(state.planReached ? Palette.orange : Palette.soft)
            if !state.waterOnly, let next = state.upcoming {
                HStack(spacing: 4) {
                    Text(next, style: .time)
                    Text("·")
                    Text(timerInterval: Date()...next, countsDown: true)
                        .monospacedDigit()
                }
                .font(.caption)
                .foregroundStyle(Palette.muted)
            } else if state.waterOnly {
                Text("\(state.water) water").font(.caption).foregroundStyle(Palette.sky)
            }
        }
        .multilineTextAlignment(alignment == .trailing ? .trailing : .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state.a11ySummary)
    }
}

private struct CompactStatus: View {
    let state: PaceyActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.waterOnly {
                Text("Water").foregroundStyle(state.planReached ? Palette.orange : Palette.sky)
            } else if let next = state.upcoming {
                Text(timerInterval: Date()...next, countsDown: true)
                    .monospacedDigit()
                    .frame(maxWidth: 44)
                    .foregroundStyle(Palette.soft)
            } else {
                Text("On pace").foregroundStyle(Palette.soft)
            }
        }
        .font(.caption.weight(.semibold))
        .accessibilityLabel(state.a11ySummary)
    }
}

private struct LoggedRow: View {
    let text: String

    var body: some View {
        HStack {
            Text(text).font(.footnote.weight(.semibold)).foregroundStyle(.white)
            Spacer(minLength: 8)
            Button(intent: UndoIntent()) {
                Text("Undo")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.mint)
                    .frame(minWidth: 64, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo: \(text)")
        }
        .padding(.horizontal, 12)
        .background(Palette.card, in: RoundedRectangle(cornerRadius: 14))
    }
}

/// + Water and + Drink. Once it's water time, + Water is the filled mint button and + Drink is plain grey.
private struct ButtonsRow: View {
    let state: PaceyActivityAttributes.ContentState

    var body: some View {
        HStack(spacing: 10) {
            Button(intent: AddWaterIntent()) {
                pill("+ Water",
                     fg: state.waterOnly ? Palette.charcoal : Palette.sky,
                     bg: state.waterOnly ? Palette.mint : Palette.card)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log a water")

            Button(intent: AddDrinkIntent()) {
                pill("+ Drink",
                     fg: state.waterOnly ? .white : Palette.charcoal,
                     bg: state.waterOnly ? Palette.raised : Palette.mint)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Log a drink")
        }
    }

    private func pill(_ title: String, fg: Color, bg: Color) -> some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(fg)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(bg, in: Capsule())
    }
}
