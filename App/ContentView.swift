import SwiftUI

struct ContentView: View {
    @State private var snapshot = ScheduleStore.load()
    @State private var selectedDate = Date()
    @State private var showPortal = false
    @State private var showSettings = false
    @State private var showWidgetGallery = false
    @State private var screenshotWidgetSize: String? = nil

    private var dayLessons: [ScheduleLesson] {
        let key = ScheduleStore.dateKey(for: selectedDate)
        return snapshot.lessons
            .filter { $0.dateKey == key }
            .sorted { $0.startMinutes < $1.startMinutes }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(snapshot.groupName.isEmpty ? "Челябинский юридический колледж" : snapshot.groupName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Моё расписание")
                            .font(.largeTitle.bold())
                    }

                    DatePicker("День", selection: $selectedDate, displayedComponents: .date)
                        .datePickerStyle(.compact)

                    if dayLessons.isEmpty {
                        ContentUnavailableView(
                            "Занятий не найдено",
                            systemImage: "calendar",
                            description: Text("Выбери день или синхронизируй расписание через личный кабинет.")
                        )
                        .padding(.top, 20)
                    } else {
                        ForEach(dayLessons) { lesson in
                            lessonCard(lesson)
                        }
                    }

                    VStack(alignment: .leading, spacing: 7) {
                        Text("Синхронизация")
                            .font(.headline)
                        Text(snapshot.status)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        if snapshot.updatedAt != .distantPast {
                            Text("Обновлено: \(snapshot.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("CHUC Schedule")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        snapshot = ScheduleStore.load()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Обновить")
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showWidgetGallery = true
                    } label: {
                        Image(systemName: "square.grid.2x2")
                    }
                    .accessibilityLabel("Предпросмотр виджетов")
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    Button {
                        showPortal = true
                    } label: {
                        Image(systemName: "person.crop.circle.badge.key")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    showPortal = true
                } label: {
                    Label("Войти в портал и обновить", systemImage: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 15)
                }
                .buttonStyle(.borderedProminent)
                .padding(.horizontal)
                .padding(.top, 8)
                .background(.ultraThinMaterial)
            }
            .sheet(isPresented: $showPortal, onDismiss: {
                snapshot = ScheduleStore.load()
            }) {
                PortalView()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showWidgetGallery) {
                WidgetGalleryView(snapshot: snapshot, initialSize: screenshotWidgetSize)
            }
            .onAppear {
                let arguments = ProcessInfo.processInfo.arguments
                if arguments.contains("--screenshot-demo") {
                    let demo = DemoSchedule.makeSnapshot()
                    ScheduleStore.save(demo)
                    snapshot = demo
                }
                if arguments.contains("--screenshot-widgets") {
                    screenshotWidgetSize = arguments.first(where: { $0.hasPrefix("--widget-family=") })
                        .map { String($0.dropFirst("--widget-family=".count)) }
                    showWidgetGallery = true
                }
            }
        }
    }

    private func lessonCard(_ lesson: ScheduleLesson) -> some View {
        HStack(alignment: .top, spacing: 13) {
            VStack(alignment: .leading, spacing: 3) {
                Text(lesson.startTime)
                    .font(.headline.monospacedDigit())
                Text(lesson.displayInterval(defaultDuration: ScheduleStore.defaultLessonDuration))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .frame(width: 62, alignment: .leading)

            VStack(alignment: .leading, spacing: 5) {
                Text(lesson.subject)
                    .font(.headline)
                Text(lesson.teacher)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                HStack(spacing: 6) {
                    Label(lesson.room, systemImage: "door.left.hand.open")
                    if !lesson.lessonType.isEmpty {
                        Text("·")
                        Text(lesson.lessonType)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 17))
    }
}

private struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var duration = ScheduleStore.defaultLessonDuration

    var body: some View {
        NavigationStack {
            Form {
                Section("Расчёт текущей пары") {
                    Stepper(value: $duration, in: 30...180, step: 5) {
                        HStack {
                            Text("Длительность пары")
                            Spacer()
                            Text("\(duration) мин.")
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("В выгрузке расписания ЧЮК указано время начала, но не окончания занятий. Пока используется настраиваемая длительность. Проверь её по звонкам колледжа.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Настройки")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        ScheduleStore.defaultLessonDuration = duration
                        dismiss()
                    }
                }
            }
        }
    }
}
