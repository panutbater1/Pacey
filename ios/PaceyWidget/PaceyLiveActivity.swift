import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

// Lock screen and Dynamic Island for a night out. Colours from the brief (section 5).
// Kept calm on purpose: the count, water, two buttons. No next-drink time or countdown.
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
    var countText: String { "\(drinks) of \(plan)" }
    var shortCountText: String { "\(drinks)/\(plan)" }
    var waterText: String { "\(water) water" }
    var accent: Color { planReached ? Palette.orange : Palette.mint }
    var a11ySummary: String {
        var t = "\(drinks) of \(plan) drinks, \(water) water."
        if planReached { t += " You've reached your plan. Switch to water from here." }
        else if waterNext { t += " Water from here." }
        return t
    }
}

struct PaceyLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PaceyActivityAttributes.self) { context in
            LockScreenView(state: context.state, logged: context.loggedPopup)
                .activityBackgroundTint(Palette.charcoal)
                .activitySystemActionForegroundColor(Palette.mint)
        } dynamicIsland: { context in
            let s = context.state
            let logged = context.loggedPopup
            return DynamicIsland {
                // The count always stays; when it changes the number rolls over (numericText).
                // For a few seconds after a lock tap, a small Undo pill takes the water text's spot
                // in a fixed-height row, so the buttons below never move.
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 8) {
                        GlassIcon(color: Palette.mint).frame(width: 22, height: 22)
                        Text(s.countText)
                            .font(.title3.weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(s.accent)
                            .contentTransition(.numericText(value: Double(s.drinks)))
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(s.drinks) of \(s.plan) drinks")
                    .frame(maxWidth: .infinity, minHeight: topRowHeight, maxHeight: topRowHeight, alignment: .leading)
                    .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    WaterOrUndo(state: s, logged: logged)
                        .frame(maxWidth: .infinity, minHeight: topRowHeight, maxHeight: topRowHeight, alignment: .trailing)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 10) {
                        if s.waterOnly { StatusLine(state: s) }
                        ButtonsRow(state: s)
                    }
                    .padding(.top, 6)
                }
            } compactLeading: {
                GlassIcon(color: Palette.mint)
                    .frame(width: 18, height: 18)
                    .accessibilityHidden(true)
            } compactTrailing: {
                // fixedSize so the island grows to fit "4 of 5" instead of cutting it off.
                Text(s.countText)
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .fixedSize()
                    .contentTransition(.numericText(value: Double(s.drinks)))
                    .foregroundStyle(s.accent)
                    .accessibilityLabel(s.a11ySummary)
            } minimal: {
                // Shown when another app shares the island: just the count, e.g. "4/5".
                Text(s.shortCountText)
                    .font(.caption2.weight(.bold))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .contentTransition(.numericText(value: Double(s.drinks)))
                    .foregroundStyle(s.accent)
                    .accessibilityLabel(s.a11ySummary)
            }
            .keylineTint(Palette.mint)
        }
    }
}

private struct LockScreenView: View {
    let state: PaceyActivityAttributes.ContentState
    let logged: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Fixed-height row: the count always stays (and rolls over when it changes);
            // only the water text swaps for a small Undo pill for a few seconds after a lock tap.
            HStack(alignment: .center, spacing: 10) {
                HStack(alignment: .center, spacing: 10) {
                    GlassIcon(color: Palette.mint).frame(width: 26, height: 26)
                    (Text(state.countText)
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(state.planReached ? Palette.orange : .white)
                     + Text(" drinks").font(.subheadline).foregroundStyle(Palette.muted))
                        .contentTransition(.numericText(value: Double(state.drinks)))
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(state.drinks) of \(state.plan) drinks")
                Spacer(minLength: 8)
                WaterOrUndo(state: state, logged: logged)
            }
            .frame(height: topRowHeight)
            if state.waterOnly { StatusLine(state: state) }
            ButtonsRow(state: state)
        }
        .padding(16)
    }
}

/// Only shown when it's water time: "You've reached your plan · Switch to water" or "Water from here".
private struct StatusLine: View {
    let state: PaceyActivityAttributes.ContentState

    var body: some View {
        Group {
            if state.planReached {
                Text("You've reached your plan").foregroundStyle(Palette.orange)
                + Text(" · Switch to water").foregroundStyle(Palette.soft)
            } else {
                Text("Water from here").foregroundStyle(Palette.soft)
            }
        }
        .font(.footnote.weight(.semibold))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The Pacey logo (design/LogoTilt): a tilted cocktail glass with two bubbles, drawn in one colour
/// so it stays readable at Dynamic Island size. Coordinates are the logo's 200x200 SVG.
private struct GlassIcon: View {
    let color: Color

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                GlassOutline().stroke(color, style: StrokeStyle(lineWidth: max(1.6, side * 0.085),
                                                                lineCap: .round, lineJoin: .round))
                GlassFill().fill(color)
            }
            .frame(width: side, height: side)
        }
    }
}

private let logoCrop = CGRect(x: 18, y: 34, width: 150, height: 150)

private func logoTransform(_ rect: CGRect) -> CGAffineTransform {
    // Crop to the drawn area of the logo (about x 26...160, y 42...176, centred) and scale into rect.
    let crop = logoCrop
    let scale = min(rect.width, rect.height) / crop.width
    let tilt = CGAffineTransform(translationX: 110, y: 105).rotated(by: -22 * .pi / 180)
        .translatedBy(x: -110, y: -105)
    let fit = CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale)
        .translatedBy(x: -crop.minX, y: -crop.minY)
    return tilt.concatenating(fit)
}

private struct GlassOutline: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 58, y: 62)); p.addLine(to: CGPoint(x: 162, y: 62))
        p.addLine(to: CGPoint(x: 110, y: 118)); p.closeSubpath()
        p.move(to: CGPoint(x: 110, y: 118)); p.addLine(to: CGPoint(x: 110, y: 164))
        p.move(to: CGPoint(x: 86, y: 168))
        p.addQuadCurve(to: CGPoint(x: 134, y: 168), control: CGPoint(x: 110, y: 158))
        return p.applying(logoTransform(rect))
    }
}

private struct GlassFill: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 76, y: 80)); p.addLine(to: CGPoint(x: 144, y: 80))
        p.addLine(to: CGPoint(x: 110, y: 113)); p.closeSubpath()
        var glass = p.applying(logoTransform(rect))
        // The bubbles aren't tilted in the logo.
        let scale = min(rect.width, rect.height) / logoCrop.width
        func bubble(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) {
            let c = CGPoint(x: rect.minX + (cx - logoCrop.minX) * scale, y: rect.minY + (cy - logoCrop.minY) * scale)
            glass.addEllipse(in: CGRect(x: c.x - r * scale, y: c.y - r * scale, width: 2 * r * scale, height: 2 * r * scale))
        }
        bubble(34, 62, 8)
        // The small bubble would touch the rim at Dynamic Island size, so only draw it when larger.
        if min(rect.width, rect.height) >= 40 { bubble(52, 76, 5) }
        return glass
    }
}


/// Height of the top row (count, plus water or Undo). Fixed so Undo never moves the buttons.
/// 44pt so Undo is a full-size tap target.
private let topRowHeight: CGFloat = 44

private extension ActivityViewContext<PaceyActivityAttributes> {
    /// Set for a few seconds after a lock tap (shows Undo): it's hidden once the content goes stale
    /// (LockLog sets staleDate) even if the follow-up update that clears it never runs.
    var loggedPopup: String? { isStale ? nil : state.lastLogged }
}

/// The water count, or for a few seconds after a lock tap, the Undo pill in its place.
private struct WaterOrUndo: View {
    let state: PaceyActivityAttributes.ContentState
    let logged: String?

    var body: some View {
        Group {
            if let logged {
                UndoButton(logged: logged)
                    .transition(.opacity.combined(with: .scale(scale: 0.9)))
            } else {
                Text(state.waterText)
                    .font(.subheadline.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(Palette.sky)
                    .contentTransition(.numericText(value: Double(state.water)))
                    .accessibilityLabel("\(state.water) water")
                    .transition(.opacity)
            }
        }
    }
}

private struct UndoButton: View {
    let logged: String

    var body: some View {
        Button(intent: UndoIntent()) {
            Text("Undo")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Palette.mint)
                .frame(minWidth: 76, minHeight: topRowHeight)
                .background(Palette.card, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(logged == "Water logged" ? "Undo last water" : "Undo last drink")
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
