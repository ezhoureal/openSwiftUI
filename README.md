# Open SwiftUI

Open SwiftUI is an experimental Swift project for rebuilding selected SwiftUI ideas from first principles. The current focus is `LazyScrollKit`: a prototype that separates scroll coordination from content layout, then connects the resulting layout model to real AppKit views.

This is not a SwiftUI replacement. It is a small research codebase for understanding the architecture behind declarative layout, lazy realization, and scroll-driven view reuse.

## Current Prototype: LazyScrollKit

`LazyScrollKit` models a vertical scroll container as a sequence of independent content segments:

- `EmptyBlock` for fixed-height eager space.
- `LazyVStack` for vertically stacked lazy rows.
- `LazyVGrid` for fixed-column lazy grids.
- `ScrollView` as the coordinator that composes every segment into one global scroll coordinate space.

The core layout layer returns lightweight `VisibleElement` records instead of directly creating platform views. That keeps layout deterministic and testable. On macOS, `LazyScrollHostingView` consumes those records and realizes them as actual `NSView` children.

## Why Decouple Scroll And Layout?

Many UI frameworks couple scrolling and layout into one specialized container:

```swift
Grid {
    ForEach { ... }
}
```

That works for a single layout shape, but it becomes awkward when one scroll surface needs a header, a lazy list, a divider, a lazy grid, and a footer. Each new composition tends to require another specialized API.

SwiftUI's approach is more flexible:

```swift
ScrollView {
    LazyVStack { ... }
    LazyVGrid { ... }
}
```

The scroll container owns the viewport. Each child layout owns its own measurement and visible-element calculation. This prototype explores that separation directly.

## Example

```swift
import LazyScrollKit

let scroll = ScrollView {
    EmptyBlock(id: "header", height: 40)

    LazyVStack(id: "rows", count: 1_000, itemHeight: 44, spacing: 8)

    EmptyBlock(id: "divider", height: 1)

    LazyVGrid(
        id: "grid",
        count: 120,
        columns: .fixed(3),
        itemHeight: 56,
        rowSpacing: 12,
        columnSpacing: 8
    )
}

let snapshot = scroll.layout(
    viewport: ScrollRect(x: 0, y: 100, width: 320, height: 480),
    overscan: 80
)

print(snapshot.contentSize)
print(snapshot.visibleElements)
```

On macOS, the layout model can be mounted into AppKit:

```swift
import AppKit
import LazyScrollKit

let host = LazyScrollHostingView(
    scrollView: scroll,
    overscan: 160
) { element, reusableView in
    let label = (reusableView as? NSTextField) ?? NSTextField(labelWithString: "")
    label.stringValue = "\(element.id)"
    return label
}
```

`LazyScrollHostingView` handles scroll-wheel input through `LazyScrollGestureController`, clamps the scroll offset to the content bounds, reuses visible child views when possible, and removes views that move offscreen.

## Run The Demo

Requirements:

- macOS 13 or newer
- Swift 6.3 or newer

Build and test:

```sh
swift build
swift test
```

Run the AppKit demo:

```sh
swift run LazyScrollKitDemo
```

## Project Layout

```text
Sources/LazyScrollKit/
  LazyScrollKit.swift          Core layout model and lazy segment types
  AppKitLazyScrollView.swift   AppKit NSView host and gesture controller

Sources/LazyScrollKitDemo/
  main.swift                   Minimal interactive macOS demo

Tests/LazyScrollKitTests/
  LazyScrollKitTests.swift     Layout and AppKit realization tests

Docs/
  PrototypeDesign.md           Prototype goals and test cases
```

## Status

Implemented:

- Declarative segment builder.
- Global vertical composition across sibling segments.
- Lazy visible-range calculation for stacks and grids.
- Overscan support.
- AppKit `NSView` realization and scroll-wheel interaction.
- Focused tests for layout, realization, and scroll clamping.

Still intentionally out of scope:

- SwiftUI-compatible public API surface.
- Variable-height item measurement.
- Stateful offscreen view preservation.
- Accessibility, keyboard navigation, and selection behavior.
- Cross-platform renderers beyond AppKit.
