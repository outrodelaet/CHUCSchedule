import SwiftUI
import WidgetKit

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let snapshot: ScheduleSnapshot
    let defaultDuration: Int
}

struct ScheduleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(date: .now, snapshot: .empty, defaultDuration: 90)
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        completion(ScheduleEntry(
            date: .now,
            snapshot: ScheduleStore.load(),
            defaultDuration: ScheduleStore.defaultLessonDuration
        ))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        let now = Date()
        let snapshot = ScheduleStore.load()
        let duration = ScheduleStore.defaultLessonDuration
        let today = ScheduleStore.dateKey(for: now)
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: now)

        var changes: [Date] = []
        for lesson in snapshot.lessons where lesson.dateKey == today {
            let start = startOfDay.addingTimeInterval(TimeInterval(lesson.startMinutes * 60))
            let end = startOfDay.addingTimeInterval(TimeInterval(lesson.endMinutes(defaultDuration: duration) * 60))
            if start > now { changes.append(start) }
            if end > now { changes.append(end) }
        }

        let dates = ([now] + changes)
            .sorted()
            .reduce(into: [Date]()) { result, date in
                if result.last != date { result.append(date) }
            }

        let entries = dates.map {
            ScheduleEntry(date: $0, snapshot: snapshot, defaultDuration: duration)
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(4 * 60 * 60))))
    }
}

struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    private var todaysLessons: [ScheduleLesson] {
        let key = ScheduleStore.dateKey(for: entry.date)
        return entry.snapshot.lessons
            .filter { $0.dateKey == key }
            .sorted { $0.startMinutes < $1.startMinutes }
    }

    private var nowMinutes: Int {
        Calendar.current.component(.hour, from: entry.date) * 60
            + Calendar.current.component(.minute, from: entry.date)
    }

    private var currentLesson: ScheduleLesson? {
        todaysLessons.first {
            nowMinutes >= $0.startMinutes &&
            nowMinutes < $0.endMinutes(defaultDuration: entry.defaultDuration)
        }
    }

    private var nextLesson: ScheduleLesson? {
        todaysLessons.first { $0.startMinutes > nowMinutes }
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall: small
            case .systemMedium: medium
            case .systemLarge: large
            default: medium
            }
        }
        .containerBackground(.background, for: .widget)
    }

    private var small: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(currentLesson == nil ? "СЛЕДУЮЩАЯ ПАРА" : "СЕЙЧАС")
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            Text((currentLesson ?? nextLesson)?.subject ?? "Занятий нет")
                .font(.headline)
                .lineLimit(3)
                .minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            if let lesson = currentLesson ?? nextLesson {
                Text(lesson.displayInterval(defaultDuration: entry.defaultDuration))
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .monospacedDigit()
                Label(lesson.room, systemImage: "door.left.hand.open")
                    .font(.caption)
                    .lineLimit(1)
                    .foregroundStyle(.secondary)
            } else {
                Text("Открой приложение")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var medium: some View {
        HStack(alignment: .top, spacing: 12) {
            lessonColumn(title: "СЕЙЧАС", lesson: currentLesson, empty: "Нет текущей пары")
            Rectangle().fill(.quaternary).frame(width: 1)
            lessonColumn(title: "ДАЛЕЕ", lesson: nextLesson, empty: "Больше пар нет")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private func lessonColumn(title: String, lesson: ScheduleLesson?, empty: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.caption2.bold())
                .foregroundStyle(.secondary)
            if let lesson {
                Text(lesson.subject)
                    .font(.headline)
                    .lineLimit(2)
                Text(lesson.displayInterval(defaultDuration: entry.defaultDuration))
                    .font(.subheadline.bold().monospacedDigit())
                    .minimumScaleFactor(0.8)
                    .lineLimit(1)
                Label(lesson.room, systemImage: "door.left.hand.open")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            } else {
                Text(empty)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("РАСПИСАНИЕ НА ДЕНЬ")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if todaysLessons.isEmpty {
                Spacer()
                Text("Занятий на сегодня нет")
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                ForEach(todaysLessons) { lesson in
                    HStack(alignment: .top, spacing: 9) {
                        Text(lesson.startTime)
                            .font(.caption.bold().monospacedDigit())
                            .frame(width: 42, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(lesson.subject)
                                .font(.caption.weight(.semibold))
                                .lineLimit(2)
                            Text([lesson.room, lesson.teacher, lesson.lessonType]
                                .filter { !$0.isEmpty }
                                .joined(separator: " · "))
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        if lesson.id == currentLesson?.id {
                            Circle().fill(.green).frame(width: 7, height: 7)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct CHUCScheduleWidget: Widget {
    let kind = "CHUCScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleProvider()) { entry in
            ScheduleWidgetView(entry: entry)
        }
        .configurationDisplayName("CHUC Schedule")
        .description("Текущая пара, следующая пара и расписание на день.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct CHUCScheduleWidgetBundle: WidgetBundle {
    var body: some Widget {
        CHUCScheduleWidget()
    }
}
