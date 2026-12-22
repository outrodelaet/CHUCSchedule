import Foundation

struct ScheduleLesson: Codable, Identifiable, Hashable {
    let dateKey: String
    let startTime: String
    let endTime: String?
    let subject: String
    let room: String
    let teacher: String
    let lessonType: String

    var id: String { "\(dateKey)|\(startTime)|\(subject)|\(room)" }
    var startMinutes: Int { Self.minutes(from: startTime) }

    func endMinutes(defaultDuration: Int) -> Int {
        if let endTime, !endTime.isEmpty {
            return Self.minutes(from: endTime)
        }
        return startMinutes + defaultDuration
    }

    func displayInterval(defaultDuration: Int) -> String {
        let end = endMinutes(defaultDuration: defaultDuration)
        let endText = String(format: "%02d:%02d", end / 60, end % 60)
        return "\(startTime)–\(endText)"
    }

    static func minutes(from value: String) -> Int {
        let parts = value.replacingOccurrences(of: ".", with: ":").split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]) else { return 0 }
        return h * 60 + m
    }
}

struct ScheduleSnapshot: Codable {
    var groupName: String
    var lessons: [ScheduleLesson]
    var updatedAt: Date
    var sourceURL: String
    var status: String

    static let empty = ScheduleSnapshot(
        groupName: "",
        lessons: [],
        updatedAt: .distantPast,
        sourceURL: "",
        status: "Войдите в личный кабинет ЧЮК и синхронизируйте расписание."
    )
}
