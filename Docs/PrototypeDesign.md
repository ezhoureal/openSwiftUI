# LazyScrollKit Prototype Design

## Use Cases

1. A vertical `ScrollView` can contain multiple sibling content segments.
2. Eager fixed-height empty blocks can appear before, between, and after lazy segments.
3. A `LazyVStack` inside a `ScrollView` reports only elements intersecting the viewport plus overscan.
4. Multiple lazy segments under the same `ScrollView` virtualize independently while sharing one global scroll coordinate space.
5. A `LazyVGrid` computes fixed columns from the available cross-axis width and reports only visible grid items.
6. The composed scroll content size includes every sibling segment, including lazy segment estimated extents.
7. Empty lazy containers are valid and contribute zero extent.
8. Local row/item state is intentionally out of scope for this prototype; offscreen realized views may be discarded.
9. Lazy items can declare a simple `Text` component that the AppKit renderer inflates into a concrete view.
10. A `LazyVStack` can contain explicit component children and one or more `ForEach` groups while inflating only visible children.

## Initial Public API

```swift
let scroll = ScrollView {
    EmptyBlock(id: "header", height: 40) {
        Text("Header")
    }

    LazyVStack(id: "rows", alignment: .leading, itemHeight: 44, spacing: 8) {
        Text("Pinned row")

        ForEach(1...1_000, id: \.self) { index in
            Text("Row \(index)")
        }
    }

    EmptyBlock(id: "divider", height: 1)

    LazyVGrid(
        id: "grid",
        columns: .fixed(3),
        itemHeight: 56,
        rowSpacing: 12,
        columnSpacing: 8
    ) {
        ForEach(1...120, id: \.self) { index in
            Text("Grid \(index)")
        }
    }
}

let snapshot = scroll.layout(
    viewport: ScrollRect(x: 0, y: 100, width: 320, height: 480),
    overscan: 80
)

snapshot.contentSize
snapshot.visibleElements
```

For the initial version, content views are modeled as fixed-height blocks and lazy items carrying simple declarative components. `LazyVStack` and `LazyVGrid` store child group metadata for explicit children and `ForEach` groups, then call a child component builder only when a child is in the visible band. The core framework returns layout records instead of realized platform views. The AppKit renderer consumes `VisibleElement` values to create, reuse, and frame `NSView` instances.

## AppKit Bridge

The prototype now includes an AppKit renderer for macOS:

```swift
let host = LazyScrollHostingView(
    scrollView: scroll,
    overscan: 160
)
```

`LazyScrollHostingView` is the `NSView` boundary. Swift layout remains the source of truth, and the host creates, removes, and frames real AppKit child views from each `VisibleElement`. `Text` currently inflates into `NSTextField`. `LazyScrollGestureController` handles scroll-wheel input and updates the host viewport; programmatic scrolling is available through `setScrollOffsetY(_:)` and `scroll(byY:)`.

Run the interactive demo with:

```sh
swift run LazyScrollKitDemo
```

## API-Level Test Cases

1. Build a `ScrollView` with one `EmptyBlock`; verify content height and one visible element.
2. Build a `ScrollView` with `EmptyBlock`, `LazyVStack`, `EmptyBlock`, and `LazyVGrid`; verify the global `y` positions compose in sibling order.
3. Call `layout` on a tall `LazyVStack`; verify the result contains a bounded visible index range instead of all items.
4. Call `layout` with overscan; verify items just outside the viewport are included.
5. Call `layout` on a `LazyVGrid`; verify column widths, row positions, and visible item indices.
6. Build a scroll with two lazy stacks separated by an eager block; verify both stacks can contribute visible elements in one snapshot.
7. Build empty stack/grid segments; verify they do not crash and do not emit visible elements.
8. Use `if` and `for` inside the builder; verify declarative control flow still emits ordered sibling segments.
9. Declare `Text` inside lazy items and verify the component reaches both layout snapshots and AppKit views.
10. Declare explicit `Text` children beside `ForEach` inside `LazyVStack`; verify child metadata and lazy component inflation.
