#if canImport(AppKit)
import AppKit

public typealias LazyScrollVisibleElementsHandler = @MainActor (
    _ snapshot: ScrollLayoutSnapshot,
    _ scrollOffsetY: Double
) -> Void

@MainActor
public final class LazyScrollGestureController: NSObject {
    private weak var hostingView: LazyScrollHostingView?

    public func attach(to hostingView: LazyScrollHostingView) {
        self.hostingView = hostingView
    }

    public func detach() {
        hostingView = nil
    }

    public func scrollWheel(with event: NSEvent) {
        guard let hostingView else { return }
        hostingView.scroll(byY: Double(event.scrollingDeltaY))
    }
}

@MainActor
public final class LazyScrollHostingView: NSView {
    public var scrollView: ScrollView {
        didSet {
            reloadData()
        }
    }

    public var overscan: Double {
        didSet {
            precondition(overscan >= 0, "LazyScrollHostingView overscan must be non-negative")
            reloadData()
        }
    }

    public var visibleElementsDidChange: LazyScrollVisibleElementsHandler?

    public private(set) var scrollOffsetY = 0.0
    public private(set) var latestSnapshot = ScrollLayoutSnapshot(
        contentSize: ScrollSize(width: 0, height: 0),
        visibleElements: []
    )

    private let gestureController: LazyScrollGestureController
    private var realizedViews: [ElementID: NSView] = [:]

    public init(
        frame frameRect: NSRect = .zero,
        scrollView: ScrollView,
        overscan: Double = 120,
        gestureController: LazyScrollGestureController = LazyScrollGestureController()
    ) {
        precondition(overscan >= 0, "LazyScrollHostingView overscan must be non-negative")
        self.scrollView = scrollView
        self.overscan = overscan
        self.gestureController = gestureController
        super.init(frame: frameRect)
        wantsLayer = true
        self.gestureController.attach(to: self)
        reloadData()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var isFlipped: Bool {
        true
    }

    public override var acceptsFirstResponder: Bool {
        true
    }

    public override func scrollWheel(with event: NSEvent) {
        gestureController.scrollWheel(with: event)
    }

    public override func layout() {
        super.layout()
        refreshLayout()
    }

    public func reloadData() {
        needsLayout = true
        refreshLayout()
    }

    public func setScrollOffsetY(_ offsetY: Double) {
        let clampedOffset = clampedScrollOffset(offsetY, contentHeight: latestSnapshot.contentSize.height)
        guard clampedOffset != scrollOffsetY else { return }
        scrollOffsetY = clampedOffset
        refreshLayout()
    }

    public func scroll(byY deltaY: Double) {
        setScrollOffsetY(scrollOffsetY - deltaY)
    }

    private func refreshLayout() {
        guard bounds.width >= 0, bounds.height >= 0 else { return }

        let viewport = ScrollRect(
            x: 0,
            y: scrollOffsetY,
            width: Double(bounds.width),
            height: Double(bounds.height)
        )
        let snapshot = scrollView.layout(viewport: viewport, overscan: overscan)
        latestSnapshot = snapshot

        let clampedOffset = clampedScrollOffset(scrollOffsetY, contentHeight: snapshot.contentSize.height)
        if clampedOffset != scrollOffsetY {
            scrollOffsetY = clampedOffset
            refreshLayout()
            return
        }

        realizeVisibleElements(snapshot.visibleElements)
        visibleElementsDidChange?(snapshot, scrollOffsetY)
    }

    private func realizeVisibleElements(_ visibleElements: [VisibleElement]) {
        let visibleIDs = Set(visibleElements.map(\.id))

        for (id, view) in realizedViews where !visibleIDs.contains(id) {
            view.removeFromSuperview()
            realizedViews[id] = nil
        }

        for element in visibleElements {
            let existingView = realizedViews[element.id]
            let view = inflateView(for: element, reusing: existingView)
            if view !== existingView {
                existingView?.removeFromSuperview()
                realizedViews[element.id] = view
                addSubview(view)
            } else if view.superview !== self {
                addSubview(view)
            }

            view.frame = NSRect(
                x: element.frame.x,
                y: element.frame.y - scrollOffsetY,
                width: element.frame.width,
                height: element.frame.height
            )
        }
    }

    private func inflateView(for element: VisibleElement, reusing reusableView: NSView?) -> NSView {
        switch element.component {
        case .empty:
            let view = reusableView ?? NSView()
            view.identifier = NSUserInterfaceItemIdentifier(element.id.rawValue)
            return view
        case let .text(text):
            let label = (reusableView as? NSTextField) ?? NSTextField(labelWithString: "")
            label.identifier = NSUserInterfaceItemIdentifier(element.id.rawValue)
            label.isBezeled = false
            label.drawsBackground = true
            label.backgroundColor = backgroundColor(for: element)
            label.textColor = .labelColor
            label.font = .systemFont(ofSize: 13, weight: .regular)
            label.lineBreakMode = .byTruncatingTail
            label.alignment = .natural
            label.stringValue = text.content
            return label
        }
    }

    private func backgroundColor(for element: VisibleElement) -> NSColor {
        switch element.kind {
        case .emptyBlock:
            return .controlAccentColor.withAlphaComponent(0.16)
        case .lazyVStackItem:
            return .textBackgroundColor
        case .lazyVGridItem:
            return .systemTeal.withAlphaComponent(0.18)
        }
    }

    private func recycleAllViews() {
        for view in realizedViews.values {
            view.removeFromSuperview()
        }
        realizedViews.removeAll()
    }

    private func clampedScrollOffset(_ proposedOffset: Double, contentHeight: Double) -> Double {
        max(0, min(proposedOffset, max(0, contentHeight - Double(bounds.height))))
    }
}
#endif
