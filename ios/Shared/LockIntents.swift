import ActivityKit
import AppIntents
import Foundation

// The lock screen and Dynamic Island buttons. iOS runs these inside the app (in the background),
// so they can save to the app's queue. Each one updates the lock screen straight away, saves the tap, and returns.

struct AddDrinkIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Log a drink"
    static var description = IntentDescription("Logs a drink in tonight's night out.")
    static var openAppWhenRun = false
    init() {}
    func perform() async throws -> some IntentResult {
        await LockLog.log("drink")
        await LockLog.hidePopupLater()
        return .result()
    }
}

struct AddWaterIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Log a water"
    static var description = IntentDescription("Logs a glass of water in tonight's night out.")
    static var openAppWhenRun = false
    init() {}
    func perform() async throws -> some IntentResult {
        await LockLog.log("water")
        await LockLog.hidePopupLater()
        return .result()
    }
}

struct UndoIntent: LiveActivityIntent {
    static var title: LocalizedStringResource = "Undo"
    static var description = IntentDescription("Undoes the last thing logged from the lock screen.")
    static var openAppWhenRun = false
    init() {}
    func perform() async throws -> some IntentResult {
        await LockLog.undo()
        return .result()
    }
}

@MainActor
enum LockLog {
    /// How long "Drink logged · Undo" stays up before it goes away by itself.
    static let popupSeconds: TimeInterval = 4
    /// Bumped on every log and undo, so an older popup timer never clears a newer one.
    private static var popupToken = 0

    static func log(_ kind: String) async {
        guard let activity = Activity<PaceyActivityAttributes>.activities.first else { return }
        LockQueue.add(kind)
        LockQueue.lastLogged = kind
        var s = activity.content.state
        if kind == "drink" {
            LockQueue.nextBefore = s.nextDrinkAt
            s.drinks += 1
            s.planReached = s.drinks >= s.plan
            s.lastLogged = "Drink logged"
            // A guess until the app catches up: the plan's gap from now.
            let next = Date().addingTimeInterval(TimeInterval(max(0, s.paceMinutes) * 60))
            let waterOnly = s.waterFromAt.map { next >= $0 } ?? false
            s.nextDrinkAt = s.planReached || waterOnly || s.paceMinutes <= 0 ? nil : next
        } else {
            s.water += 1
            s.lastLogged = "Water logged"
        }
        popupToken += 1
        // staleDate is the backup: the views hide the popup once it passes, even if hidePopupLater can't run.
        await activity.update(ActivityContent(state: s, staleDate: Date().addingTimeInterval(popupSeconds)))
        NotificationCenter.default.post(name: .paceyLockQueue, object: nil)
    }

    static func undo() async {
        guard let activity = Activity<PaceyActivityAttributes>.activities.first,
              let kind = LockQueue.lastLogged else { return }
        LockQueue.undo()
        LockQueue.lastLogged = nil
        var s = activity.content.state
        if kind == "drink" {
            s.drinks = max(0, s.drinks - 1)
            s.planReached = s.drinks >= s.plan
            s.nextDrinkAt = LockQueue.nextBefore // as it was before that drink
        } else {
            s.water = max(0, s.water - 1)
        }
        s.lastLogged = nil
        popupToken += 1
        await activity.update(ActivityContent(state: s, staleDate: nil))
        NotificationCenter.default.post(name: .paceyLockQueue, object: nil)
    }

    /// After a few seconds, take the "logged" popup away (counts stay). Skipped if something newer
    /// happened meanwhile: another tap, an Undo, or the app already sent fresh numbers.
    /// Not awaited, so the button is free again straight away. If iOS suspends the app first,
    /// the staleDate set in log() still hides the popup.
    static func hidePopupLater() {
        let token = popupToken
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(popupSeconds * 1_000_000_000))
            guard token == popupToken,
                  let activity = Activity<PaceyActivityAttributes>.activities.first,
                  activity.content.state.lastLogged != nil else { return }
            var s = activity.content.state
            s.lastLogged = nil
            await activity.update(ActivityContent(state: s, staleDate: nil))
        }
    }
}
