@MainActor
func run() {
    var duringUpdate = false
    var expired = 0
    var token = ""
    func check(_ value: Bool, _ label: String) {
        if !value { print("FAIL: \(label)"); exit(1) }
    }
    var parent = NativeTurnstile(resetSignal: 7, onToken: { token = $0 }, onExpired: {
        check(!duringUpdate, "reset synchronously publishes form state during updateUIView")
        expired += 1
        token = ""
    }, onUnavailable: {})
    let host = NativeTurnstile.Coordinator(parent)
    let web = WKWebView()
    host.web = web
    func update() {
        duringUpdate = true
        parent.updateUIView(web, context: .init(coordinator: host))
        duringUpdate = false
    }
    update()
    check(web.scripts.isEmpty && expired == 0, "restored initial signal must not reset")
    host.documentReady = true
    // The auth owner has already cleared the token before advancing this signal.
    parent.resetSignal += 1
    update()
    check(web.scripts == ["nsTurnstileReset()"] && expired == 0, "reset must reach the widget once without a form write")
    update()
    check(web.scripts.count == 1, "redraw must not reset a second time")
    host.documentReady = false
    parent.resetSignal += 1
    update()
    check(web.scripts.count == 1, "unready document must not evaluate reset JavaScript")
    host.base = URL(string: "https://fixture.invalid/")!
    host.loaded = true
    let origin = WKSecurityOrigin(protocol: "https", host: "fixture.invalid", port: 443)
    let frame = WKFrameInfo(isMainFrame: true, request: URLRequest(url: host.base!), securityOrigin: origin)
    func message(_ kind: String, _ value: String = "") {
        host.userContentController(WKUserContentController(), didReceive: WKScriptMessage(
            webView: web, name: "__nsBridge", frameInfo: frame, body: ["kind": kind, "value": value]))
    }
    message("token", "fixture-only")
    check(token == "fixture-only", "trusted token must still reach the owner")
    message("expired")
    check(token.isEmpty && expired == 1, "real expiry must still clear the form")
    host.closed = true
    message("expired")
    check(expired == 1, "closed coordinator must reject late expiry")
    print("PASS: production updateUIView reset ownership and expiry callbacks (boundary stand-ins, not UI automation)")
}
MainActor.assumeIsolated { run() }