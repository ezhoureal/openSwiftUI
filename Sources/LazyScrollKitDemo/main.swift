#if canImport(AppKit)
import AppKit
import LazyScrollKit

@MainActor
final class DemoDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let scroll = ScrollView {
            EmptyBlock(id: "header", height: 52) {
                Text("LazyScrollKit")
            }

            LazyVStack(id: "rows", alignment: .leading, itemHeight: 44, spacing: 8) {
                ForEach(1...1_000, id: \.self) { index in
                    Text("Row \(index)")
                }
            }

            EmptyBlock(id: "divider", height: 1)

            LazyVGrid(
                id: "grid",
                columns: .fixed(3),
                itemHeight: 72,
                rowSpacing: 10,
                columnSpacing: 10
            ) {
                ForEach(1...240, id: \.self) { index in
                    Text("Grid \(index)")
                }
            }

            EmptyBlock(id: "footer", height: 80) {
                Text("Footer")
            }
        }

        let host = LazyScrollHostingView(
            frame: NSRect(x: 0, y: 0, width: 420, height: 640),
            scrollView: scroll,
            overscan: 160
        )

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "LazyScrollKit Demo"
        window.contentView = host
        window.center()
        window.makeKeyAndOrderFront(nil)
        self.window = window
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

let app = NSApplication.shared
let delegate = DemoDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
app.run()
#else
print("LazyScrollKitDemo requires AppKit.")
#endif
