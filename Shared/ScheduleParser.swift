import Foundation

enum ScheduleParser {
    static func parse(_ rawText: String, sourceURL: String) -> ScheduleSnapshot {
        let text = rawText
            .replacingOccurrences(of: "\u{00a0}", with: " ")
            .replacingOccurrences(of: "\r", with: "\n")

        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let year = selectedYear(in: lines) ?? Calendar.current.component(.year, from: Date())
        let group = detectedGroup(in: lines) ?? "Моё расписание"

        var currentDateKey: String?
        var current: Draft?
        var lessons: [ScheduleLesson] = []

        func finishDraft() {
            guard let draft = current,
                  let dateKey = draft.dateKey,
                  let subject = draft.subject,
                  !subject.isEmpty else { return }

            lessons.append(ScheduleLesson(
                dateKey: dateKey,
                startTime: draft.startTime,
                endTime: draft.endTime,
                subject: subject,
                room: draft.room ?? "Не указана",
                teacher: draft.teacher ?? "Не указан",
                lessonType: draft.lessonType ?? ""
            ))
        }

        for line in lines {
            if let date = dayDate(from: line, year: year) {
                finishDraft()
                current = nil
                currentDateKey = date
                continue
            }

            if let time = parseTimeLine(line) {
                finishDraft()
                current = Draft(
                    dateKey: currentDateKey,
                    startTime: time.start,
                    endTime: time.end,
                    subject: time.trailingText.isEmpty ? nil : time.trailingText,
                    room: nil,
                    teacher: nil,
                    lessonType: nil
                )
                continue
            }

            guard current != nil else { continue }
            let lower = line.lowercased()

            if lower.hasPrefix("преподаватель") {
                current?.teacher = line.components(separatedBy: ":")
                    .dropFirst()
                    .joined(separator: ":")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                continue
            }

            if isNoise(line) { continue }

            if let activity = activityType(in: line) {
                current?.lessonType = activity.type
                let roomPart = String(line[..<activity.range.lowerBound])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !roomPart.isEmpty { current?.room = roomPart }
                continue
            }

            if current?.room == nil && looksLikeRoom(line) {
                current?.room = line
                continue
            }

            if current?.subject == nil {
                current?.subject = line
            } else if current?.room == nil && line.count < 30 && !line.contains(":") {
                current?.room = line
            }
        }

        finishDraft()

        let unique = Dictionary(grouping: lessons, by: \.id)
            .compactMap { $0.value.first }
            .sorted {
                if $0.dateKey == $1.dateKey { return $0.startMinutes < $1.startMinutes }
                return $0.dateKey < $1.dateKey
            }

        let status = unique.isEmpty
            ? "Страница открыта, но занятия не распознаны. Нужна проверка структуры страницы портала."
            : "Загружено занятий: \(unique.count). Окончание пары рассчитывается по настройке длительности, если сайт его не показывает."

        return ScheduleSnapshot(
            groupName: group,
            lessons: unique,
            updatedAt: Date(),
            sourceURL: sourceURL,
            status: status
        )
    }

    private struct Draft {
        let dateKey: String?
        let startTime: String
        let endTime: String?
        var subject: String?
        var room: String?
        var teacher: String?
        var lessonType: String?
    }

    private static func detectedGroup(in lines: [String]) -> String? {
        let pattern = #"^[А-ЯA-Z]{1,5}-\d{1,2}-\d{2,4}$"#
        return lines.first { $0.range(of: pattern, options: .regularExpression) != nil }
    }

    private static func selectedYear(in lines: [String]) -> Int? {
        let pattern = #"\d{1,2}\.\d{1,2}\s*[—–-]\s*\d{1,2}\.\d{1,2}\.(\d{4})"#
        return firstCapture(pattern, in: lines.joined(separator: " ")).flatMap(Int.init)
    }

    private static func dayDate(from line: String, year: Int) -> String? {
        let days = ["понедельник", "вторник", "среда", "четверг", "пятница", "суббота", "воскресенье"]
        let lower = line.lowercased()
        guard days.contains(where: { lower.hasPrefix($0) }) else { return nil }

        guard let regex = try? NSRegularExpression(pattern: #"(\d{1,2})\.(\d{1,2})"#),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let dayRange = Range(match.range(at: 1), in: line),
              let monthRange = Range(match.range(at: 2), in: line),
              let day = Int(line[dayRange]),
              let month = Int(line[monthRange]) else {
            return nil
        }

        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day

        guard let date = Calendar.current.date(from: components) else { return nil }
        return ScheduleStore.dateKey(for: date)
    }

    private static func parseTimeLine(_ line: String) -> (start: String, end: String?, trailingText: String)? {
        let pattern = #"^(\d{1,2}):([0-5]\d)(?:\s*[-–—]\s*(\d{1,2}):([0-5]\d))?(?:\s+(.+))?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) else {
            return nil
        }

        func group(_ index: Int) -> String? {
            guard index < match.numberOfRanges,
                  let range = Range(match.range(at: index), in: line) else { return nil }
            return String(line[range])
        }

        guard let hour = group(1), let minute = group(2) else { return nil }
        let start = String(format: "%02d:%02d", Int(hour) ?? 0, Int(minute) ?? 0)

        var end: String?
        if let endHour = group(3), let endMinute = group(4) {
            end = String(format: "%02d:%02d", Int(endHour) ?? 0, Int(endMinute) ?? 0)
        }

        return (start, end, group(5) ?? "")
    }

    private static func activityType(in line: String) -> (type: String, range: Range<String.Index>)? {
        let types = ["консультация", "практика", "экзамен", "лекция", "зачёт", "зачет", "лабораторная"]
        for type in types {
            if let range = line.range(of: type, options: [.caseInsensitive]) {
                return (String(line[range]), range)
            }
        }
        return nil
    }

    private static func looksLikeRoom(_ line: String) -> Bool {
        let pattern = #"^(ауд\.?\s*)?([0-9]{1,4}[а-яА-Я]?)$|^(спортзал|спортзал №\s*\d+)$"#
        return line.range(of: pattern, options: .regularExpression) != nil
    }

    private static func isNoise(_ line: String) -> Bool {
        let lower = line.lowercased()
        return lower.contains("http://")
            || lower.contains("https://")
            || lower.contains("страница")
            || lower.contains("выбранная неделя")
            || lower.contains("моё расписание")
            || lower.contains("мое расписание")
            || lower == "занятий нет"
    }

    private static func firstCapture(_ pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              match.numberOfRanges > 1,
              let range = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[range])
    }
}
