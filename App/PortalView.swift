import SwiftUI
import WebKit

struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pageText = ""
    @State private var pageURL = "https://www.chuc.ru/newlk/schedule/"
    @State private var status = "Войдите в личный кабинет. Когда откроется таблица «Моё расписание», нажмите «Синхронизировать»."

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                CollegeWebView(pageText: $pageText, pageURL: $pageURL)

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
                    .disabled(pageText.isEmpty)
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
            }
        }
    }

    private func syncSchedule() {
        let snapshot = ScheduleParser.parse(pageText, sourceURL: pageURL)
        ScheduleStore.save(snapshot)
        status = snapshot.status
    }
}

private struct CollegeWebView: UIViewRepresentable {
    @Binding var pageText: String
    @Binding var pageURL: String

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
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
        context.coordinator.parent = self
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var parent: CollegeWebView
        weak var webView: WKWebView?

        init(parent: CollegeWebView) {
            self.parent = parent
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self, weak webView] in
                guard let self, let webView else { return }

                // Preserve table columns as tab-separated cells. The portal screenshot
                // shows a real timetable table: time, subject, type, teacher, room.
                let script = """
                (() => {
                    const bodyText = document.body ? document.body.innerText : '';
                    const group = bodyText.match(/[А-ЯA-Z]{1,5}-\\d{1,2}-\\d{2,4}/);
                    const tables = Array.from(document.querySelectorAll('table'));
                    const rows = tables.flatMap(table =>
                        Array.from(table.querySelectorAll('tr')).map(row =>
                            Array.from(row.querySelectorAll('th, td'))
                                .map(cell => (cell.innerText || cell.textContent || '').trim().replace(/\\s+/g, ' '))
                                .join('\\t')
                        )
                    ).filter(row => row.replace(/\\t/g, '').trim().length > 0);
                    if (rows.length > 0) {
                        return (group ? group[0] + '\\n' : '') + rows.join('\\n');
                    }
                    return bodyText;
                })();
                """

                webView.evaluateJavaScript(script) { result, _ in
                    DispatchQueue.main.async {
                        guard let text = result as? String else { return }
                        self.parent.pageText = text
                        self.parent.pageURL = webView.url?.absoluteString ?? ""
                    }
                }
            }
        }
    }
}
