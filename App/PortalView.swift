import SwiftUI
import WebKit

struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pageText = ""
    @State private var pageURL = "https://www.chuc.ru/newlk/schedule/"
    @State private var reloadTrigger = 0
    @State private var status = "Войдите в личный кабинет. Когда откроется таблица «Моё расписание», приложение прочитает её."

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CollegeWebView(reloadTrigger: reloadTrigger) { text, url in
                    pageText = text
                    pageURL = url

                    guard !text.isEmpty else { return }
                    let preview = ScheduleParser.parse(text, sourceURL: url)
                    status = preview.lessons.isEmpty
                        ? "Страница загружена. Откройте нужную неделю расписания."
                        : "Найдено занятий: \(preview.lessons.count). Проверьте неделю и нажмите «Синхронизировать»."
                }

                VStack(spacing: 8) {
                    Text(status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        syncSchedule()
                    } label: {
                        Label("Синхронизировать расписание", systemImage: "arrow.down.doc")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSynchronize)
                }
                .padding()
                .background(.bar)
            }
            .navigationTitle("Портал ЧЮК")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Закрыть") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        pageText = ""
                        status = "Обновляю страницу портала…"
                        reloadTrigger += 1
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("Перезагрузить портал")
                }
            }
        }
    }

    private var canSynchronize: Bool {
        let value = pageText.lowercased()
        return value.contains("дисциплина")
            && value.contains("преподаватель")
            && value.contains("аудитория")
    }

    private func syncSchedule() {
        let snapshot = ScheduleParser.parse(pageText, sourceURL: pageURL)
        guard !snapshot.lessons.isEmpty else {
            status = "Занятия не распознаны. Не изменял сохранённое расписание."
            return
        }

        ScheduleStore.save(snapshot)
        status = "Готово: сохранено занятий — \(snapshot.lessons.count). Виджеты обновлены."
    }
}

private struct CollegeWebView: UIViewRepresentable {
    let reloadTrigger: Int
    let onPageText: (String, String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(reloadTrigger: reloadTrigger, onPageText: onPageText)
    }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: URL(string: "https://www.chuc.ru/newlk/schedule/")!))
        context.coordinator.webView = view
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.onPageText = onPageText
        if context.coordinator.reloadTrigger != reloadTrigger {
            context.coordinator.reloadTrigger = reloadTrigger
            uiView.reload()
        }
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var reloadTrigger: Int
        var onPageText: (String, String) -> Void
        weak var webView: WKWebView?
        private var navigationGeneration = 0

        init(
            reloadTrigger: Int,
            onPageText: @escaping (String, String) -> Void
        ) {
            self.reloadTrigger = reloadTrigger
            self.onPageText = onPageText
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            navigationGeneration += 1
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            let generation = navigationGeneration
            extractPageText(from: webView, generation: generation, attempt: 0)
        }

        private func extractPageText(
            from webView: WKWebView,
            generation: Int,
            attempt: Int
        ) {
            guard generation == navigationGeneration else { return }

            let delays: [TimeInterval] = [0.8, 1.6, 2.8]
            let delay = delays[min(attempt, delays.count - 1)]

            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self, weak webView] in
                guard let self, let webView,
                      generation == self.navigationGeneration else { return }

                // CHUC timetable's actual table structure:
                // table.lk-data-table.lk-schedule-table.lk-schedule-groups
                // Each lesson row has five cells: time, subject, type, teacher, room.
                // Read visible text only; do not copy href values or Teams meeting URLs.
                let script = """
                (() => {
                    const bodyText = document.body ? document.body.innerText : '';
                    const group = bodyText.match(/[А-ЯA-Z]{1,5}-\\d{1,2}-\\d{2,4}/);
                    const table = document.querySelector(
                        'table.lk-data-table.lk-schedule-table.lk-schedule-groups'
                    );

                    if (!table) return bodyText;

                    const rows = Array.from(table.querySelectorAll('thead tr, tbody tr'))
                        .map(row => {
                            const cells = Array.from(row.querySelectorAll(':scope > th, :scope > td'));
                            return cells
                                .map(cell => (cell.innerText || cell.textContent || '')
                                    .trim().replace(/\\s+/g, ' '))
                                .join('\\t');
                        })
                        .filter(row => row.replace(/\\t/g, '').trim().length > 0);

                    return (group ? group[0] + '\\n' : '') + rows.join('\\n');
                })();
                """

                webView.evaluateJavaScript(script) { [weak self, weak webView] result, _ in
                    guard let self, let webView,
                          generation == self.navigationGeneration else { return }

                    if let text = result as? String,
                       !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        self.onPageText(text, webView.url?.absoluteString ?? "")
                    }

                    if attempt + 1 < delays.count {
                        self.extractPageText(
                            from: webView,
                            generation: generation,
                            attempt: attempt + 1
                        )
                    }
                }
            }
        }
    }
}
