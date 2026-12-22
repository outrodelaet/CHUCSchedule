import SwiftUI
import WidgetKit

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
