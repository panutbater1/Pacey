import ActivityKit
import Foundation

/// The night on the lock screen and in the Dynamic Island. Shared by the app and the widget.
struct PaceyActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var drinks: Int
        var plan: Int
        var water: Int
        /// When the next drink fits the plan. nil when there's no wait (or the plan is reached).
        var nextDrinkAt: Date?
        var planReached: Bool
        /// Past last call or the home-by time: water from here.
        var waterNext: Bool
        /// Short message after a lock screen tap, for example "Water logged". Shows Undo while set.
        var lastLogged: String?
        /// Used on the lock screen to guess the next drink time before the app catches up.
        var paceMinutes: Int
        var waterFromAt: Date?
    }
}

extension PaceyActivityAttributes.ContentState {
    /// From the web app's message (see liveInfo in prototype/Main.dc.html). Times there are in ms.
    init?(web body: [String: Any]) {
        func int(_ k: String) -> Int { (body[k] as? NSNumber)?.intValue ?? 0 }
        func date(_ k: String) -> Date? {
            guard let ms = (body[k] as? NSNumber)?.doubleValue else { return nil }
            return Date(timeIntervalSince1970: ms / 1000)
        }
        guard (body["active"] as? Bool) == true else { return nil }
        self.init(drinks: int("drinks"), plan: max(1, int("plan")), water: int("water"),
                  nextDrinkAt: date("nextDrinkAt"), planReached: (body["planReached"] as? Bool) ?? false,
                  waterNext: (body["waterNext"] as? Bool) ?? false, lastLogged: nil,
                  paceMinutes: int("paceMinutes"), waterFromAt: date("waterFromAt"))
    }
}

/// Lock screen taps waiting for the app. No App Groups (free teams can't use them), so this is the
/// app's own UserDefaults: the buttons' intents run inside the app, not the widget.
enum LockQueue {
    private static let key = "pacey.lockQueue.v1"
    private static let lastKey = "pacey.lockLast.v1"
    private static let nextKey = "pacey.lockNextBefore.v1"

    static var actions: [[String: Any]] {
        UserDefaults.standard.array(forKey: key) as? [[String: Any]] ?? []
    }

    static func add(_ type: String) {
        var list = actions
        list.append(["type": type, "at": Date().timeIntervalSince1970 * 1000])
        UserDefaults.standard.set(list, forKey: key)
    }

    /// Undo of a tap the app hasn't seen yet just removes it; otherwise the app undoes its last entry.
    static func undo() {
        var list = actions
        if let last = list.last?["type"] as? String, last == "drink" || last == "water" {
            list.removeLast()
            UserDefaults.standard.set(list, forKey: key)
        } else {
            add("undo")
        }
    }

    /// The app handled the first `count` actions.
    static func remove(first count: Int) {
        var list = actions
        list.removeFirst(min(count, list.count))
        UserDefaults.standard.set(list, forKey: key)
    }

    /// What the last lock screen tap logged ("drink" or "water"), so Undo can put the counts back.
    static var lastLogged: String? {
        get { UserDefaults.standard.string(forKey: lastKey) }
        set { UserDefaults.standard.set(newValue, forKey: lastKey) }
    }

    /// The next drink time before the last lock screen drink, for Undo.
    static var nextBefore: Date? {
        get { UserDefaults.standard.object(forKey: nextKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: nextKey) }
    }
}

extension Notification.Name {
    /// Posted after a lock screen tap, so a running app can pick it up straight away.
    static let paceyLockQueue = Notification.Name("pacey.lockQueue")
}
