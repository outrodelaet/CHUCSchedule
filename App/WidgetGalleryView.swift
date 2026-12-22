import SwiftUI
import WidgetKit

private enum PreviewWidgetSize: String, CaseIterable, Identifiable {
    case small
    case medium
    case large

    var id: String { rawValue }
    var title: String {
        switch self {
        case .small: return "Малый"
        case .medium: return "Средний"
        case .large: return "Большой"
        }
    }
    var family: WidgetFamily {
        switch self {
        case .small: return .systemSmall
        case .medium: return .systemMedium
        case .large: return .systemLarge
        }
    }
    // Inner preview size; the surrounding 14pt padding forms the widget card.
    // These dimensions fit a modern iPhone's home-screen widget column.
    var cardWidth: CGFloat {
        switch self {
        case .small: return 142
        case .medium, .large: return 306
        }
    }

    var cardHeight: CGFloat {
        switch self {
        case .small, .medium: return 142
        case .large: return 320
        }
    }
}

struct WidgetGalleryView: View {
    let snapshot: ScheduleSnapshot
    @State private var selectedSize: PreviewWidgetSize

    init(snapshot: ScheduleSnapshot, initialSize: String? = nil) {
        self.snapshot = snapshot
        _selectedSize = State(initialValue: PreviewWidgetSize(rawValue: initialSize ?? "") ?? .medium)
    }

    private var previewDate: Date {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let today = calendar.startOfDay(for: Date())
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) ?? today
        let wednesday = calendar.date(byAdding: .day, value: 2, to: monday) ?? today
        return calendar.date(bySettingHour: 15, minute: 20, second: 0, of: wednesday) ?? wednesday
    }

    private var previewEntry: ScheduleEntry {
        ScheduleEntry(date: previewDate, snapshot: snapshot, defaultDuration: 90)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("ПРЕДПРОСМОТР")
                        .font(.caption.bold())
                        .tracking(1.2)
                        .foregroundStyle(.secondary)
                    Text("Виджеты расписания")
                        .font(.title2.bold())
                    Text("Это тот же SwiftUI-компонент, который использует расширение WidgetKit.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Picker("Размер", selection: $selectedSize) {
                    ForEach(PreviewWidgetSize.allCases) { size in
                        Text(size.title).tag(size)
                    }
                }
                .pickerStyle(.segmented)

                Spacer(minLength: 0)

                ScheduleWidgetView(
                    entry: previewEntry,
                    previewFamily: selectedSize.family
                )
                .frame(width: selectedSize.cardWidth, height: selectedSize.cardHeight)
                .padding(14)
                .background(
                    Color(uiColor: .secondarySystemBackground),
                    in: RoundedRectangle(cornerRadius: 28, style: .continuous)
                )
                .shadow(color: .black.opacity(0.10), radius: 16, y: 7)
                .frame(maxWidth: .infinity)

                VStack(spacing: 4) {
                    Text("Группа ИС-1-25")
                        .font(.headline)
                    Text("Пример отображения · пара длится 90 минут")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Тестовые данные, не актуальное расписание")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                }

                Spacer(minLength: 0)
            }
            .padding(20)
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Виджеты")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
