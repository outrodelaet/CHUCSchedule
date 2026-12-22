import Foundation
import WidgetKit

enum ScheduleStore {
    static let groupID = "group.com.outro.CHUCSchedule"
    private static let snapshotKey = "schedule.snapshot.v2"
    private static let durationKey = "schedule.defaultLessonDuration"

    static var defaults: UserDefaults {
        UserDefaults(suiteName: groupID) ?? .standard
    }

    static func load() -> ScheduleSnapshot {
        guard let data = defaults.data(forKey: snapshotKey),
              let snapshot = try? JSONDecoder().decode(ScheduleSnapshot.self, from: data) else {
            return .empty
        }
        return snapshot
    }

    static func save(_ snapshot: ScheduleSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: snapshotKey)
        WidgetCenter.shared.reloadAllTimelines()
    }

    static var defaultLessonDuration: Int {
        get {
            let value = defaults.integer(forKey: durationKey)
            return value == 0 ? 90 : min(max(value, 30), 180)
        }
        set {
            defaults.set(min(max(newValue, 30), 180), forKey: durationKey)
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    static func dateKey(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
