import AppKit
import WebKit

// A floating panel on the right screen edge. Collapsed it is a small bump;
// expanded it shows the liquid rail. It never activates the app until the
// user picks an action that needs the main window.
final class EdgePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class EdgeWidget: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    static let defaultsKey = "KOBOEdgeWidget"
    private let panel: EdgePanel
    private let web: WKWebView
    private let collapsed = NSSize(width: 30, height: 100)
    private let expanded = NSSize(width: 420, height: 620)
    private let stats: () -> [String: Int]
    private let onAction: ([String: String]) -> Void
    private var isOpen = false

    init(resources: URL, stats: @escaping () -> [String: Int], onAction: @escaping ([String: String]) -> Void) {
        self.stats = stats
        self.onAction = onAction
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        web = WKWebView(frame: NSRect(origin: .zero, size: collapsed), configuration: config)
        panel = EdgePanel(contentRect: NSRect(origin: .zero, size: collapsed),
                          styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        config.userContentController.add(self, name: "widget")
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.isReleasedWhenClosed = false
        panel.contentView = web
        web.loadFileURL(resources.appendingPathComponent("widget.html"), allowingReadAccessTo: resources)
        place()
        NotificationCenter.default.addObserver(self, selector: #selector(place),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    var visible: Bool { panel.isVisible }
    func show() { place(); panel.orderFrontRegardless() }
    func hide() { panel.orderOut(nil) }

    @objc private func place() {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let area = screen.visibleFrame
        let size = isOpen ? expanded : collapsed
        let origin = NSPoint(x: area.maxX - size.width, y: area.midY - size.height / 2)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
    }

    func refresh() {
        guard isOpen, let data = try? JSONSerialization.data(withJSONObject: stats()),
              let json = String(data: data, encoding: .utf8) else { return }
        web.evaluateJavaScript("window.widgetStats && window.widgetStats(\(json))")
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, message.frameInfo.request.url?.isFileURL == true,
              let body = message.body as? [String: Any], let op = body["op"] as? String else { return }
        let text = String((body["text"] as? String ?? "").prefix(4000))
        switch op {
        case "open":
            isOpen = true
            place()
            refresh()
            web.evaluateJavaScript("window.widgetOpened && window.widgetOpened()")
        case "closed":
            isOpen = false
            place()
        case "capture": onAction(["kind": "capture", "text": text])
        case "search": onAction(["kind": "search", "text": text])
        case "drive", "brain", "settings": onAction(["kind": op])
        default: break
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let name = action.request.url?.lastPathComponent
        decisionHandler(action.request.url?.isFileURL == true && name == "widget.html" ? .allow : .cancel)
    }
}
