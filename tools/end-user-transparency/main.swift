// Native window for End User Transparency. The UI is a local web page so the
// same code also runs headless (python3 server.py --open) for testing.
import Cocoa
import WebKit

let port = 47821

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var server: Process?

    func applicationDidFinishLaunching(_ note: Notification) {
        let res = Bundle.main.resourcePath!
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/python3")
        p.arguments = ["\(res)/server.py", "--port", "\(port)"]
        let out = Pipe()
        p.standardOutput = out
        try? p.run()
        server = p

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 820),
                          styleMask: [.titled, .closable, .resizable, .miniaturizable],
                          backing: .buffered, defer: false)
        window.title = "End User Transparency"
        window.center()
        web = WKWebView(frame: window.contentView!.bounds)
        web.autoresizingMask = [.width, .height]
        window.contentView!.addSubview(web)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        // Load once the server prints READY. The admin prompt comes first,
        // so this can take as long as the user needs to approve it.
        DispatchQueue.global().async {
            let line = String(data: out.fileHandleForReading.availableData, encoding: .utf8) ?? ""
            DispatchQueue.main.async {
                if line.contains("READY") {
                    self.web.load(URLRequest(url: URL(string: "http://127.0.0.1:\(port)/")!))
                } else {
                    self.web.loadHTMLString("<p style='font:14px -apple-system;padding:40px'>The local server did not start. Is port \(port) in use by another copy?</p>", baseURL: nil)
                }
            }
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }

    // The root collector watches the server's PID, so ending the server ends it too.
    func applicationWillTerminate(_ note: Notification) { server?.terminate() }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
