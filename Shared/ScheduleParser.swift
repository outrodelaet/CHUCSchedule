import Foundation

enum ScheduleParser {
    /// Parses the tab-separated rows extracted from the authenticated CHUC timetable table.
    /// Expected columns: time, subject, lesson type, teacher, room.
    static func parse(_ rawText: String, sourceURL: String) -> ScheduleSnapshot {
        let lines = rawText
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let group = detectedGroup(in: lines) ?? "Моё расписание"
        let fallbackYear = Calendar.current.component(.year, from: Date())

        var currentDateKey: String?
        var lessons: [ScheduleLesson] = []

        for line in lines {
            let cells = line
                .split(separator: "\t", omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }

            guard let firstCell = cells.first else { continue }

            // CHUC uses a dedicated <tr class="lk-date-row"> for each weekday.
            if let dateKey = dayDate(from: firstCell, fallbackYear: fallbackYear) {
                currentDateKey = dateKey
                continue
            }

            // Header row and "Занятий нет" rows do not begin with a valid time.
            guard cells.count >= 5,
                  let startTime = parseClock(cells[0]),
                  let dateKey = currentDateKey else {
                continue
            }

            let subject = cells[1]
            guard !subject.isEmpty else { continue }

            let lesson = ScheduleLesson(
                dateKey: dateKey,
                startTime: startTime,
                endTime: nil,
                subject: subject,
                room: cells[4].isEmpty ? "Не указана" : cells[4],
                teacher: cells[3].isEmpty ? "Не указан" : cells[3],
                lessonType: cells[2]
            )

            lessons.append(lesson)
        }

        let uniqueLessons = Dictionary(grouping: lessons, by: \.id)
            .compactMap { $0.value.first }
            .sorted {
                if $0.dateKey == $1.dateKey {
                    return $0.startMinutes < $1.startMinutes
                }
                return $0.dateKey < $1.dateKey
            }

        let status = uniqueLessons.isEmpty
            ? "Таблица открыта, но занятий не найдено. Проверьте выбранную неделю."
            : "Группа \(group) · загружено занятий: \(uniqueLessons.count)."

        return ScheduleSnapshot(
            groupName: group,
            lessons: uniqueLessons,
            updatedAt: Date(),
            sourceURL: sourceURL,
            status: status
        )
    }

    private static func detectedGroup(in lines: [String]) -> String? {
        let pattern = #"^[А-ЯA-Z]{1,5}-\d{1,2}-\d{2,4}$"#
        return lines.first { $0.range(of: pattern, options: .regularExpression) != nil }
    }

    private static func dayDate(from line: String, fallbackYear: Int) -> String? {
        let days = [
            "понедельник", "вторник", "среда", "четверг",
            "пятница", "суббота", "воскресенье"
        ]
        let lower = line.lowercased()
        guard days.contains(where: { lower.contains($0) }) else { return nil }

        let pattern = #"(?<!\d)(\d{1,2})\.(\d{1,2})(?:\.(\d{4}))?(?!\d)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let dayRange = Range(match.range(at: 1), in: line),
              let monthRange = Range(match.range(at: 2), in: line),
              let day = Int(line[dayRange]),
              let month = Int(line[monthRange]) else {
            return nil
        }

        var year = fallbackYear
        if match.range(at: 3).location != NSNotFound,
           let yearRange = Range(match.range(at: 3), in: line),
           let explicitYear = Int(line[yearRange]) {
            year = explicitYear
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day

        guard let date = Calendar(identifier: .gregorian).date(from: components) else {
            return nil
        }

        return ScheduleStore.dateKey(for: date)
    }

    private static func parseClock(_ value: String) -> String? {
        let pattern = #"^(\d{1,2}):([0-5]\d)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: value, range: NSRange(value.startIndex..., in: value)),
              let hourRange = Range(match.range(at: 1), in: value),
              let minuteRange = Range(match.range(at: 2), in: value),
              let hour = Int(value[hourRange]),
              let minute = Int(value[minuteRange]),
              (0...23).contains(hour) else {
            return nil
        }

        return String(format: "%02d:%02d", hour, minute)
    }
}
