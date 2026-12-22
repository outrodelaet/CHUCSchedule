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
        var draft: Draft?
        var lessons: [ScheduleLesson] = []

        func finishDraft() {
            guard let item = draft,
                  let dateKey = item.dateKey,
                  let subject = item.subject?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !subject.isEmpty else { return }

            lessons.append(ScheduleLesson(
                dateKey: dateKey,
                startTime: item.startTime,
                endTime: item.endTime,
                subject: subject,
                room: item.room ?? "Не указана",
                teacher: item.teacher ?? "Не указан",
                lessonType: item.lessonType ?? ""
            ))
        }

        for line in lines {
            let cells = line.contains("\t")
                ? line.split(separator: "\t", omittingEmptySubsequences: false)
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                : [line]

            let nonEmptyCells = cells.filter { !$0.isEmpty }
            let dateCandidate = nonEmptyCells.first ?? line

            if let date = dayDate(from: dateCandidate, year: year) {
                finishDraft()
                draft = nil
                currentDateKey = date
                continue
            }

            // Real portal table: time, discipline, type, teacher, room.
            if cells.count >= 2, let time = parseClock(cells[0]) {
                finishDraft()
                let lesson = ScheduleLesson(
                    dateKey: currentDateKey ?? "",
                    startTime: time,
                    endTime: nil,
                    subject: cells[safe: 1] ?? "Занятие",
                    room: cells[safe: 4].flatMap { $0.isEmpty ? nil : $0 } ?? "Не указана",
                    teacher: cells[safe: 3].flatMap { $0.isEmpty ? nil : $0 } ?? "Не указан",
                    lessonType: cells[safe: 2] ?? ""
                )
                if !lesson.dateKey.isEmpty && lesson.subject != "Занятие" {
                    lessons.append(lesson)
                }
                draft = nil
                continue
            }

            // Also support table cells flattened into one item per text line.
            if let time = parseClock(line) {
                finishDraft()
                draft = Draft(
                    dateKey: currentDateKey,
                    startTime: time,
                    endTime: nil,
                    subject: nil,
                    room: nil,
                    teacher: nil,
                    lessonType: nil
                )
                continue
            }

            guard draft != nil, !isNoise(line), !isHeader(line) else { continue }

            if line.localizedCaseInsensitiveHasPrefix("преподаватель") {
                draft?.teacher = valueAfterColon(line)
                continue
            }

            if let type = activityType(in: line) {
                draft?.lessonType = type
                continue
            }

            if draft?.subject == nil {
                draft?.subject = line
            } else if draft?.teacher == nil && looksLikeTeacher(line) {
                draft?.teacher = line
            } else if draft?.room == nil && looksLikeRoom(line) {
                draft?.room = line
            } else if draft?.teacher == nil {
                draft?.teacher = line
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
            ? "Страница открыта, но занятия не распознаны. Проверьте, что открыта таблица «Моё расписание»."
            : "Загружено занятий: \(unique.count). Данные взяты из таблицы личного кабинета."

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
        guard days.contains(where: { lower.contains($0) }) else { return nil }

        let pattern = #"(?<!\d)(\d{1,2})\.(\d{1,2})\.(\d{4})(?!\d)"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let dayRange = Range(match.range(at: 1), in: line),
              let monthRange = Range(match.range(at: 2), in: line),
              let yearRange = Range(match.range(at: 3), in: line),
              let day = Int(line[dayRange]),
              let month = Int(line[monthRange]),
              let actualYear = Int(line[yearRange]) else {
            return nil
        }

        var components = DateComponents()
        components.year = actualYear == 0 ? year : actualYear
        components.month = month
        components.day = day

        guard let date = Calendar.current.date(from: components) else { return nil }
        return ScheduleStore.dateKey(for: date)
    }

    private static func parseClock(_ line: String) -> String? {
        let pattern = #"^(\d{1,2}):([0-5]\d)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)),
              let hourRange = Range(match.range(at: 1), in: line),
              let minuteRange = Range(match.range(at: 2), in: line),
              let hour = Int(line[hourRange]),
              let minute = Int(line[minuteRange]),
              (0...23).contains(hour) else {
            return nil
        }
        return String(format: "%02d:%02d", hour, minute)
    }

    private static func activityType(in line: String) -> String? {
        let types = [
            "консультация", "практика", "экзамен", "лекция",
            "зачёт", "зачет", "лабораторная", "зачёт / экзамен / аттестация"
        ]
        return types.first { line.localizedCaseInsensitiveContains($0) }
    }

    private static func looksLikeRoom(_ line: String) -> Bool {
        let pattern = #"^(ауд\.?\s*)?([0-9]{1,4}[а-яА-Я]?)$|^(спортзал|спортзал №\s*\d+)$"#
        return line.range(of: pattern, options: .regularExpression) != nil
    }

    private static func looksLikeTeacher(_ line: String) -> Bool {
        line.range(of: #"[А-ЯЁ][а-яё]+\s+[А-ЯЁ]\.[А-ЯЁ]\."#, options: .regularExpression) != nil
    }

    private static func isHeader(_ line: String) -> Bool {
        let lower = line.lowercased()
        return ["время", "дисциплина", "тип", "преподаватель", "аудитория"]
            .contains { lower == $0 }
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

    private static func valueAfterColon(_ line: String) -> String? {
        let parts = line.components(separatedBy: ":")
        guard parts.count > 1 else { return nil }
        return parts.dropFirst().joined(separator: ":")
            .trimmingCharacters(in: .whitespacesAndNewlines)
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

private extension String {
    func localizedCaseInsensitiveHasPrefix(_ prefix: String) -> Bool {
        lowercased().hasPrefix(prefix.lowercased())
    }
}

private extension Array where Element == String {
    subscript(safe index: Int) -> String? {
        indices.contains(index) ? self[index] : nil
    }
}
