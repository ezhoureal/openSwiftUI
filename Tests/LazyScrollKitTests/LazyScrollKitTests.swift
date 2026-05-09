import Testing
@testable import LazyScrollKit
#if canImport(AppKit)
import AppKit
#endif

@Test func emptyBlockReportsContentSizeAndVisibility() {
    let scroll = ScrollView {
        EmptyBlock(id: "header", height: 40)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 0, width: 320, height: 100))

    #expect(snapshot.contentSize == ScrollSize(width: 320, height: 40))
    #expect(snapshot.visibleElements == [
        VisibleElement(
            id: "header",
            segmentID: "header",
            kind: .emptyBlock,
            index: nil,
            frame: ScrollRect(x: 0, y: 0, width: 320, height: 40)
        )
    ])
}

@Test func siblingSegmentsComposeIntoOneGlobalScrollSpace() {
    let scroll = ScrollView {
        EmptyBlock(id: "header", height: 20)
        LazyVStack(id: "rows", count: 3, itemHeight: 10, spacing: 2)
        EmptyBlock(id: "divider", height: 1)
        LazyVGrid(id: "grid", count: 4, columns: .fixed(2), itemHeight: 30, rowSpacing: 5, columnSpacing: 10)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 0, width: 110, height: 200))

    #expect(snapshot.contentSize == ScrollSize(width: 110, height: 20 + 34 + 1 + 65))
    #expect(snapshot.visibleElements.map(\.id) == [
        "header",
        "rows.item-0",
        "rows.item-1",
        "rows.item-2",
        "divider",
        "grid.item-0",
        "grid.item-1",
        "grid.item-2",
        "grid.item-3",
    ])
    #expect(snapshot.visibleElements.first { $0.id == "rows.item-0" }?.frame.y == 20)
    #expect(snapshot.visibleElements.first { $0.id == "divider" }?.frame.y == 54)
    #expect(snapshot.visibleElements.first { $0.id == "grid.item-0" }?.frame.y == 55)
}

@Test func lazyVStackOnlyReportsVisibleItems() {
    let scroll = ScrollView {
        LazyVStack(id: "rows", count: 1_000, itemHeight: 10, spacing: 0)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 250, width: 100, height: 30))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 10_000))
    #expect(snapshot.visibleElements.map(\.index) == [25, 26, 27])
}

@Test func overscanIncludesItemsOutsideTheViewport() {
    let scroll = ScrollView {
        LazyVStack(id: "rows", count: 100, itemHeight: 10, spacing: 0)
    }

    let snapshot = scroll.layout(
        viewport: ScrollRect(x: 0, y: 250, width: 100, height: 30),
        overscan: 10
    )

    #expect(snapshot.visibleElements.map(\.index) == [24, 25, 26, 27, 28])
}

@Test func lazyVGridComputesColumnsRowsAndVisibleItems() {
    let scroll = ScrollView {
        LazyVGrid(id: "grid", count: 10, columns: .fixed(3), itemHeight: 20, rowSpacing: 5, columnSpacing: 6)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 25, width: 312, height: 25))

    #expect(snapshot.contentSize == ScrollSize(width: 312, height: 95))
    #expect(snapshot.visibleElements.map(\.index) == [3, 4, 5])

    let firstVisible = snapshot.visibleElements[0]
    let secondVisible = snapshot.visibleElements[1]
    let thirdVisible = snapshot.visibleElements[2]

    #expect(firstVisible.frame == ScrollRect(x: 0, y: 25, width: 100, height: 20))
    #expect(secondVisible.frame == ScrollRect(x: 106, y: 25, width: 100, height: 20))
    #expect(thirdVisible.frame == ScrollRect(x: 212, y: 25, width: 100, height: 20))
}

@Test func multipleLazySiblingsCanContributeVisibleElementsTogether() {
    let scroll = ScrollView {
        LazyVStack(id: "top", count: 5, itemHeight: 10)
        EmptyBlock(id: "gap", height: 5)
        LazyVStack(id: "bottom", count: 5, itemHeight: 10)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 40, width: 100, height: 30))

    #expect(snapshot.visibleElements.map(\.id) == [
        "top.item-4",
        "gap",
        "bottom.item-0",
        "bottom.item-1",
    ])
}

@Test func emptyLazySegmentsAreValidAndDoNotEmitElements() {
    let scroll = ScrollView {
        EmptyBlock(id: "header", height: 10)
        LazyVStack(id: "rows", count: 0, itemHeight: 10)
        LazyVGrid(id: "grid", count: 0, columns: .fixed(2), itemHeight: 10)
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 0, width: 100, height: 100))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 10))
    #expect(snapshot.visibleElements.map(\.id) == ["header"])
}

@Test func scrollContentBuilderSupportsConditionalsAndLoops() {
    let includeHeader = true

    let scroll = ScrollView {
        if includeHeader {
            EmptyBlock(id: "header", height: 10)
        }

        for section in 0..<2 {
            LazyVStack(id: ElementID("section-\(section)"), count: 1, itemHeight: 20)
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 0, width: 100, height: 100))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 50))
    #expect(snapshot.visibleElements.map(\.id) == [
        "header",
        "section-0.item-0",
        "section-1.item-0",
    ])
}

@Test func textComponentsAreDeclaredInsideLazyItems() {
    let scroll = ScrollView {
        EmptyBlock(id: "header", height: 10) {
            Text("Header")
        }

        LazyVStack(id: "rows", count: 2, itemHeight: 20) { index in
            Text("Row \(index)")
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 0, width: 100, height: 100))

    #expect(snapshot.visibleElements.map(\.component) == [
        .text(Text("Header")),
        .text(Text("Row 0")),
        .text(Text("Row 1")),
    ])
}

@Test func lazyVStackSupportsForEachAndExplicitChildren() {
    var inflatedValues: [Int] = []
    func makeText(_ value: Int) -> Text {
        inflatedValues.append(value)
        return Text("Row \(value)")
    }

    let scroll = ScrollView {
        LazyVStack(id: "rows", alignment: .leading, itemHeight: 10) {
            Text("Pinned")

            ForEach(1...100, id: \.self) { value in
                makeText(value)
            }

            Text("Tail")
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 20, width: 100, height: 20))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 1_020))
    #expect(inflatedValues == [2, 3])
    #expect(snapshot.visibleElements.map(\.id) == [
        "rows.forEach-1.2",
        "rows.forEach-1.3",
    ])
    #expect(snapshot.visibleElements.map(\.component) == [
        .text(Text("Row 2")),
        .text(Text("Row 3")),
    ])
    #expect(snapshot.visibleElements.map(\.lazyVStackChildMetadata) == [
        LazyVStackChildMetadata(childIndex: 2, groupIndex: 1, localIndex: 1, dataID: "2"),
        LazyVStackChildMetadata(childIndex: 3, groupIndex: 1, localIndex: 2, dataID: "3"),
    ])
}

@Test func lazyVStackInflatesMultipleForEachGroupsAndExplicitChildrenOnDemand() {
    var inflatedGroupA: [Int] = []
    var inflatedGroupB: [Int] = []

    func groupAText(_ value: Int) -> Text {
        inflatedGroupA.append(value)
        return Text("A \(value)")
    }

    func groupBText(_ value: Int) -> Text {
        inflatedGroupB.append(value)
        return Text("B \(value)")
    }

    let scroll = ScrollView {
        LazyVStack(id: "mixed", alignment: .leading, itemHeight: 10) {
            Text("Top")

            ForEach(10...12, id: \.self) { value in
                groupAText(value)
            }

            Text("Middle")

            ForEach(20...22, id: \.self) { value in
                groupBText(value)
            }

            Text("Bottom")
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 30, width: 100, height: 40))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 90))
    #expect(inflatedGroupA == [12])
    #expect(inflatedGroupB == [20, 21])
    #expect(snapshot.visibleElements.map(\.id) == [
        "mixed.forEach-1.12",
        "mixed.child-4",
        "mixed.forEach-3.20",
        "mixed.forEach-3.21",
    ])
    #expect(snapshot.visibleElements.map(\.component) == [
        .text(Text("A 12")),
        .text(Text("Middle")),
        .text(Text("B 20")),
        .text(Text("B 21")),
    ])
    #expect(snapshot.visibleElements.map(\.lazyVStackChildMetadata) == [
        LazyVStackChildMetadata(childIndex: 3, groupIndex: 1, localIndex: 2, dataID: "12"),
        LazyVStackChildMetadata(childIndex: 4, groupIndex: 2, localIndex: 0, dataID: nil),
        LazyVStackChildMetadata(childIndex: 5, groupIndex: 3, localIndex: 0, dataID: "20"),
        LazyVStackChildMetadata(childIndex: 6, groupIndex: 3, localIndex: 1, dataID: "21"),
    ])
}

@Test func lazyVGridSupportsForEachAndExplicitChildren() {
    var inflatedValues: [Int] = []
    func makeText(_ value: Int) -> Text {
        inflatedValues.append(value)
        return Text("Grid \(value)")
    }

    let scroll = ScrollView {
        LazyVGrid(
            id: "grid",
            columns: .fixed(2),
            itemHeight: 10,
            rowSpacing: 5,
            columnSpacing: 10
        ) {
            Text("Pinned")

            ForEach(1...100, id: \.self) { value in
                makeText(value)
            }

            Text("Tail")
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 15, width: 110, height: 10))

    #expect(snapshot.contentSize == ScrollSize(width: 110, height: 760))
    #expect(inflatedValues == [2, 3])
    #expect(snapshot.visibleElements.map(\.id) == [
        "grid.forEach-1.2",
        "grid.forEach-1.3",
    ])
    #expect(snapshot.visibleElements.map(\.component) == [
        .text(Text("Grid 2")),
        .text(Text("Grid 3")),
    ])
    #expect(snapshot.visibleElements.map(\.frame) == [
        ScrollRect(x: 0, y: 15, width: 50, height: 10),
        ScrollRect(x: 60, y: 15, width: 50, height: 10),
    ])
    #expect(snapshot.visibleElements.map(\.lazyVGridChildMetadata) == [
        LazyVGridChildMetadata(childIndex: 2, groupIndex: 1, localIndex: 1, dataID: "2"),
        LazyVGridChildMetadata(childIndex: 3, groupIndex: 1, localIndex: 2, dataID: "3"),
    ])
}

@Test func lazyVGridInflatesMultipleForEachGroupsAndExplicitChildrenOnDemand() {
    var inflatedGroupA: [Int] = []
    var inflatedGroupB: [Int] = []

    func groupAText(_ value: Int) -> Text {
        inflatedGroupA.append(value)
        return Text("A \(value)")
    }

    func groupBText(_ value: Int) -> Text {
        inflatedGroupB.append(value)
        return Text("B \(value)")
    }

    let scroll = ScrollView {
        LazyVGrid(id: "mixedGrid", columns: .fixed(2), itemHeight: 10) {
            Text("Top")

            ForEach(10...12, id: \.self) { value in
                groupAText(value)
            }

            Text("Middle")

            ForEach(20...22, id: \.self) { value in
                groupBText(value)
            }

            Text("Bottom")
        }
    }

    let snapshot = scroll.layout(viewport: ScrollRect(x: 0, y: 10, width: 100, height: 20))

    #expect(snapshot.contentSize == ScrollSize(width: 100, height: 50))
    #expect(inflatedGroupA == [11, 12])
    #expect(inflatedGroupB == [20])
    #expect(snapshot.visibleElements.map(\.id) == [
        "mixedGrid.forEach-1.11",
        "mixedGrid.forEach-1.12",
        "mixedGrid.child-4",
        "mixedGrid.forEach-3.20",
    ])
    #expect(snapshot.visibleElements.map(\.component) == [
        .text(Text("A 11")),
        .text(Text("A 12")),
        .text(Text("Middle")),
        .text(Text("B 20")),
    ])
    #expect(snapshot.visibleElements.map(\.lazyVGridChildMetadata) == [
        LazyVGridChildMetadata(childIndex: 2, groupIndex: 1, localIndex: 1, dataID: "11"),
        LazyVGridChildMetadata(childIndex: 3, groupIndex: 1, localIndex: 2, dataID: "12"),
        LazyVGridChildMetadata(childIndex: 4, groupIndex: 2, localIndex: 0, dataID: nil),
        LazyVGridChildMetadata(childIndex: 5, groupIndex: 3, localIndex: 0, dataID: "20"),
    ])
}

#if canImport(AppKit)
@Test @MainActor func lazyScrollHostingViewRealizesAppKitViewsForVisibleElements() {
    let scroll = ScrollView {
        LazyVStack(id: "rows", count: 100, itemHeight: 10) { index in
            Text("Row \(index)")
        }
    }

    let host = LazyScrollHostingView(
        frame: NSRect(x: 0, y: 0, width: 100, height: 30),
        scrollView: scroll,
        overscan: 0
    )

    #expect(host.latestSnapshot.visibleElements.map(\.id) == [
        "rows.item-0",
        "rows.item-1",
        "rows.item-2",
    ])
    #expect(host.subviews.map { ElementID($0.identifier?.rawValue ?? "") } == [
        "rows.item-0",
        "rows.item-1",
        "rows.item-2",
    ])
    #expect(host.subviews.compactMap { ($0 as? NSTextField)?.stringValue } == [
        "Row 0",
        "Row 1",
        "Row 2",
    ])

    host.setScrollOffsetY(40)

    #expect(host.scrollOffsetY == 40)
    #expect(host.latestSnapshot.visibleElements.map(\.id) == [
        "rows.item-4",
        "rows.item-5",
        "rows.item-6",
    ])
    #expect(host.subviews.count == 3)
    #expect(host.subviews.map(\.frame.origin.y).sorted() == [0, 10, 20])
    #expect(host.subviews.compactMap { ($0 as? NSTextField)?.stringValue } == [
        "Row 4",
        "Row 5",
        "Row 6",
    ])
}

@Test @MainActor func lazyScrollHostingViewClampsProgrammaticScrolling() {
    let scroll = ScrollView {
        LazyVStack(id: "rows", count: 5, itemHeight: 10)
    }

    let host = LazyScrollHostingView(
        frame: NSRect(x: 0, y: 0, width: 100, height: 30),
        scrollView: scroll,
        overscan: 0
    )

    host.setScrollOffsetY(1_000)

    #expect(host.scrollOffsetY == 20)
    #expect(host.latestSnapshot.visibleElements.map(\.id) == [
        "rows.item-2",
        "rows.item-3",
        "rows.item-4",
    ])
}
#endif
