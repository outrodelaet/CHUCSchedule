import SwiftUI
import WebKit

struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pageText = ""
    @State private var pageURL = "https://www.chuc.ru/newlk/schedule/"
    @State private var reloadTrigger = 0
    @State private var status = "Войдите в личный кабинет. Когда откроется таблица «Моё расписание», нажмите «Синхронизировать»."

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CollegeWebView(reloadTrigger: reloadTrigger) { text, url in
                    pageText = text
                    pageURL = url
                    if !text.isEmpty {
                        status = "Страница прочитана. Проверьте, что открыта нужная неделя."
                    }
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
            status = "Таблица не распознана. Убедитесь, что открыто «Моё расписание» и нужная неделя полностью загрузилась."
            return
        }
        ScheduleStore.save(snapshot)
        status = snapshot.status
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

                let script = """
                (() => {
                    const bodyText = document.body ? document.body.innerText : '';
                    const group = bodyText.match(/[А-ЯA-Z]{1,5}-\\d{1,2}-\\d{2,4}/);
                    const headerWords = ['дисциплина', 'преподаватель', 'аудитория'];
                    const tables = Array.from(document.querySelectorAll('table'));
                    const timetable = tables.find(table => {
                        const text = (table.innerText || '').toLocaleLowerCase();
                        return headerWords.every(word => text.includes(word));
                    });

                    const rowNodes = timetable
                        ? Array.from(timetable.querySelectorAll('tr'))
                        : Array.from(document.querySelectorAll('[role="row"], .schedule-row, .table-row, .timetable-row'));

                    const rows = rowNodes.map(row => {
                        let cells = Array.from(row.querySelectorAll('th, td'));
                        if (cells.length === 0) {
                            cells = Array.from(row.querySelectorAll('[role="cell"], [role="columnheader"]'));
                        }
                        return cells
                            .map(cell => (cell.innerText || cell.textContent || '')
                                .trim().replace(/\\s+/g, ' '))
                            .join('\\t');
                    }).filter(row => row.replace(/\\t/g, '').trim().length > 0);

                    if (rows.length > 1) {
                        return (group ? group[0] + '\\n' : '') + rows.join('\\n');
                    }
                    return bodyText;
                })();
                """

                webView.evaluateJavaScript(script) { [weak self, weak webView] result, _ in
                    guard let self, let webView,
                          generation == self.navigationGeneration else { return }

                    if let text = result as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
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
