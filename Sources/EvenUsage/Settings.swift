import Foundation
import UsageCore

/// User settings kept in UserDefaults.
enum Settings {
    private static let useWeekdaysKey = "useWeekdays"
    /// Calendar weekday numbers (1 = Sunday … 7 = Saturday). Default Mon–Sat.
    static let defaultUseWeekdays: Set<Int> = [2, 3, 4, 5, 6, 7]

    /// The app was called ClaudeUsageBar before 0.2.0 and Alan's Claude Bar (AlanClaudeBar)
    /// before 0.6.0. On the first launch, carry the newest one's settings over.
    ///
    /// The Claude.ai account stays behind: its session cookies belong to the old app, so
    /// the user signs in again. So does "used today", which is counted per account.
    static func migrateFromOldName() {
        guard !d.bool(forKey: "migratedFromOldName") else { return }
        d.set(true, forKey: "migratedFromOldName")

        let keys = [useWeekdaysKey, "showLeft", "showUsedToday", "cachedUsage", "cachedUsageAt"]
        for id in ["io.github.enf-alan.alan-claude-bar", "io.github.enf-alan.claude-usage-bar"] {
            guard let old = UserDefaults(suiteName: id) else { continue }
            let values = keys.compactMap { key in old.object(forKey: key).map { (key, $0) } }
            guard !values.isEmpty else { continue }
            for (key, value) in values { d.set(value, forKey: key) }
            return
        }
    }

    /// "0.2.0", or "dev" when not built by scripts/package.sh.
    static var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
        return (v == nil || v == "__VERSION__") ? "dev" : v!
    }

    static var useWeekdays: Set<Int> {
        get {
            guard let arr = UserDefaults.standard.array(forKey: useWeekdaysKey) as? [Int] else {
                return defaultUseWeekdays
            }
            let set = Set(arr.filter { (1...7).contains($0) })
            return set.isEmpty ? defaultUseWeekdays : set
        }
        set {
            UserDefaults.standard.set(newValue.sorted(), forKey: useWeekdaysKey)
        }
    }

    // MARK: Which numbers the menu bar shows (an icon when none is)

    static var showUsed: Bool {
        get { d.object(forKey: "showUsed") as? Bool ?? true }
        set { d.set(newValue, forKey: "showUsed") }
    }

    static var showLeft: Bool {
        get { d.object(forKey: "showLeft") as? Bool ?? true }
        set { d.set(newValue, forKey: "showLeft") }
    }

    static var showUsedToday: Bool {
        get { d.object(forKey: "showUsedToday") as? Bool ?? true }
        set { d.set(newValue, forKey: "showUsedToday") }
    }

    /// Off at first, so an update doesn't make the menu bar item wider.
    static var showTotalLeft: Bool {
        get { d.object(forKey: "showTotalLeft") as? Bool ?? false }
        set { d.set(newValue, forKey: "showTotalLeft") }
    }

    // MARK: Claude.ai account (no cookies here: those stay in WebKit's store)

    private static let d = UserDefaults.standard

    /// The claude.ai organization whose usage is shown; nil when not signed in.
    static var webOrg: Organization? {
        get { d.data(forKey: "webOrg").flatMap { try? JSONDecoder().decode(Organization.self, from: $0) } }
        set { d.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "webOrg") }
    }

    /// Every organization of the signed-in account, for the Organization menu.
    static var webOrgs: [Organization] {
        get { d.data(forKey: "webOrgs").flatMap { try? JSONDecoder().decode([Organization].self, from: $0) } ?? [] }
        set { d.set(try? JSONEncoder().encode(newValue), forKey: "webOrgs") }
    }

    /// Set when claude.ai rejected the session; cleared by signing in again.
    static var webSessionExpired: Bool {
        get { d.bool(forKey: "webSessionExpired") }
        set { d.set(newValue, forKey: "webSessionExpired") }
    }

    /// What "used today" is counted from.
    static var dayUsage: DayUsage? {
        get { d.data(forKey: "dayUsage").flatMap { try? JSONDecoder().decode(DayUsage.self, from: $0) } }
        set { d.set(newValue.flatMap { try? JSONEncoder().encode($0) }, forKey: "dayUsage") }
    }

    // MARK: Last good usage response, shown at once on launch

    static var cachedUsage: (data: Data, at: Date)? {
        get {
            guard let data = d.data(forKey: "cachedUsage"), let at = d.object(forKey: "cachedUsageAt") as? Date else { return nil }
            return (data, at)
        }
        set {
            d.set(newValue?.data, forKey: "cachedUsage")
            d.set(newValue?.at, forKey: "cachedUsageAt")
        }
    }
}
