import SwiftUI
import WebKit

struct BrowserWebView: View {
    @ObservedObject var tab: BrowserTab

    var body: some View {
        BrowserWebViewRepresentable(tab: tab)
            .id(tab.id)
    }
}

private struct BrowserWebViewRepresentable: UIViewRepresentable {
    @ObservedObject var tab: BrowserTab

    func makeUIView(context: Context) -> WKWebView {
        tab.webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}
}
