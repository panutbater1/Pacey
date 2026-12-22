import ActivityKit
import Foundation

/// Starts, updates and ends the lock screen Live Activity from the web app's messages
/// (window.webkit.messageHandlers.pacey, sent by desktop/app/runtime.js).
@MainActor
final class LiveActivityController {
    static let shared = LiveActivityController()

    func handle(_ body: [String: Any]) {
        guard let state = PaceyActivityAttributes.ContentState(web: body) else {
            // No night running: end the lock screen, including one left over from an old night.
            LockQueue.lastLogged = nil
            Task { await endAll() }
            return
        }
        // Lock screen taps the app hasn't applied yet: the web numbers are behind, so wait for them.
        guard LockQueue.actions.isEmpty else { return }
        LockQueue.lastLogged = nil
        Task { await show(state) }
    }

    private func show(_ state: PaceyActivityAttributes.ContentState) async {
        let content = ActivityContent(state: state, staleDate: nil)
        let all = Activity<PaceyActivityAttributes>.activities
        if let current = all.first {
            await current.update(content)
            for extra in all.dropFirst() { await extra.end(nil, dismissalPolicy: .immediate) }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return } // Live Activities are off in Settings
        do {
            _ = try Activity.request(attributes: PaceyActivityAttributes(), content: content, pushType: nil)
        } catch {
            print("Pacey: couldn't start the lock screen activity: \(error)")
        }
    }

    private func endAll() async {
        for activity in Activity<PaceyActivityAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }
}
