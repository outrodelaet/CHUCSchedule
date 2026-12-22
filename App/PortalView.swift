import SwiftUI
import WebKit

struct PortalView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pageText = ""
    @State private var pageURL = "https://www.chuc.ru/newlk/schedule/"
    @State private var status = "Войди в личный кабинет. Когда откроется расписание, нажми «Синхронизировать»."
    @State private var isSaving = false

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
                        if isSaving {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Label("Синхронизировать расписание", systemImage: "arrow.down.doc")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(pageText.isEmpty || isSaving)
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
        isSaving = true
        let snapshot = ScheduleParser.parse(pageText, sourceURL: pageURL)
        ScheduleStore.save(snapshot)
        status = snapshot.status
        isSaving = false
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
                webView.evaluateJavaScript("document.body ? document.body.innerText : ''") { result, _ in
                    DispatchQueue.main.async {
                        if let text = result as? String {
                            self.parent.pageText = text
                            self.parent.pageURL = webView.url?.absoluteString ?? ""
                        }
                    }
                }
            }
        }
    }
}
