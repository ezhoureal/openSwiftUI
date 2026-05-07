#if canImport(AppKit)
import AppKit
import LazyScrollKit

@MainActor
final class DemoDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let scroll = ScrollView {
            EmptyBlock(id: "header", height: 52)
            LazyVStack(id: "rows", count: 1_000, itemHeight: 44, spacing: 8)
            EmptyBlock(id: "divider", height: 1)
            LazyVGrid(
                id: "grid",
                count: 240,
                columns: .fixed(3),
                itemHeight: 72,
                rowSpacing: 10,
                columnSpacing: 10
            )
            EmptyBlock(id: "footer", height: 80)
        }

        let host = LazyScrollHostingView(
            frame: NSRect(x: 0, y: 0, width: 420, height: 640),
            scrollView: scroll,
            overscan: 160
        ) { element, reusableView in
            let label = (reusableView as? NSTextField) ?? NSTextField(labelWithString: "")
            label.isBezeled = false
            label.drawsBackground = true
            label.lineBreakMode = .byTruncatingTail
            label.font = .systemFont(ofSize: 13, weight: .medium)
            label.stringValue = self.title(for: element)
            label.backgroundColor = self.backgroundColor(for: element)
            label.textColor = .labelColor
            return label
        }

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

    private func title(for element: VisibleElement) -> String {
        switch element.kind {
        case .emptyBlock:
            return "\(element.id)"
        case .lazyVStackItem:
            return "Row \(element.index ?? 0)"
        case .lazyVGridItem:
            return "Grid \(element.index ?? 0)"
        }
    }

    private func backgroundColor(for element: VisibleElement) -> NSColor {
        switch element.kind {
        case .emptyBlock:
            return .controlAccentColor.withAlphaComponent(0.20)
        case .lazyVStackItem:
            return .textBackgroundColor
        case .lazyVGridItem:
            return .systemTeal.withAlphaComponent(0.22)
        }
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
