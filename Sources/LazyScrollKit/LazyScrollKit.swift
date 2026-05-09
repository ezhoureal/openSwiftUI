import Foundation

public struct ElementID: Hashable, ExpressibleByStringLiteral, CustomStringConvertible {
    public let rawValue: String

    public init(_ rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }

    public var description: String {
        rawValue
    }

    func child(_ component: String) -> ElementID {
        ElementID("\(rawValue).\(component)")
    }
}

public struct ScrollSize: Equatable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

public struct ScrollRect: Equatable {
    public var x: Double
    public var y: Double
    public var width: Double
    public var height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    public var minY: Double { y }
    public var maxY: Double { y + height }

    func intersectsVerticalBand(minY bandMinY: Double, maxY bandMaxY: Double) -> Bool {
        maxY > bandMinY && minY < bandMaxY
    }
}

public enum VisibleElementKind: Equatable {
    case emptyBlock
    case lazyVStackItem
    case lazyVGridItem
}

public enum HorizontalAlignment: Equatable {
    case leading
    case center
    case trailing
}

public struct Text: Equatable, ExpressibleByStringLiteral {
    public var content: String

    public init(_ content: String) {
        self.content = content
    }

    public init(stringLiteral value: String) {
        self.content = value
    }
}

public enum ScrollComponent: Equatable {
    case empty
    case text(Text)
}

public protocol ScrollComponentConvertible {
    var scrollComponent: ScrollComponent { get }
}

extension Text: ScrollComponentConvertible {
    public var scrollComponent: ScrollComponent {
        .text(self)
    }
}

@resultBuilder
public enum ScrollComponentBuilder {
    public static func buildBlock() -> ScrollComponent {
        .empty
    }

    public static func buildBlock(_ component: ScrollComponent) -> ScrollComponent {
        component
    }

    public static func buildExpression<C: ScrollComponentConvertible>(_ expression: C) -> ScrollComponent {
        expression.scrollComponent
    }

    public static func buildExpression(_ expression: String) -> ScrollComponent {
        .text(Text(expression))
    }
}

public struct LazyVStackChildMetadata: Equatable {
    public var childIndex: Int
    public var groupIndex: Int
    public var localIndex: Int
    public var dataID: String?

    public init(childIndex: Int, groupIndex: Int, localIndex: Int, dataID: String?) {
        self.childIndex = childIndex
        self.groupIndex = groupIndex
        self.localIndex = localIndex
        self.dataID = dataID
    }
}

public struct LazyVGridChildMetadata: Equatable {
    public var childIndex: Int
    public var groupIndex: Int
    public var localIndex: Int
    public var dataID: String?

    public init(childIndex: Int, groupIndex: Int, localIndex: Int, dataID: String?) {
        self.childIndex = childIndex
        self.groupIndex = groupIndex
        self.localIndex = localIndex
        self.dataID = dataID
    }
}

public struct VisibleElement: Equatable {
    public var id: ElementID
    public var segmentID: ElementID
    public var kind: VisibleElementKind
    public var index: Int?
    public var frame: ScrollRect
    public var component: ScrollComponent
    public var lazyVStackChildMetadata: LazyVStackChildMetadata?
    public var lazyVGridChildMetadata: LazyVGridChildMetadata?

    public init(
        id: ElementID,
        segmentID: ElementID,
        kind: VisibleElementKind,
        index: Int?,
        frame: ScrollRect,
        component: ScrollComponent = .empty,
        lazyVStackChildMetadata: LazyVStackChildMetadata? = nil,
        lazyVGridChildMetadata: LazyVGridChildMetadata? = nil
    ) {
        self.id = id
        self.segmentID = segmentID
        self.kind = kind
        self.index = index
        self.frame = frame
        self.component = component
        self.lazyVStackChildMetadata = lazyVStackChildMetadata
        self.lazyVGridChildMetadata = lazyVGridChildMetadata
    }
}

public struct ScrollLayoutSnapshot: Equatable {
    public var contentSize: ScrollSize
    public var visibleElements: [VisibleElement]

    public init(contentSize: ScrollSize, visibleElements: [VisibleElement]) {
        self.contentSize = contentSize
        self.visibleElements = visibleElements
    }
}

public protocol ScrollContentSegment {
    var segmentID: ElementID { get }

    func extent(crossAxis: Double) -> Double

    func visibleElements(
        in localVisibleBand: ClosedRange<Double>,
        segmentOriginY: Double,
        crossAxis: Double
    ) -> [VisibleElement]
}

public struct AnyScrollContentSegment: ScrollContentSegment {
    public let segmentID: ElementID

    private let extentImpl: (Double) -> Double
    private let visibleElementsImpl: (ClosedRange<Double>, Double, Double) -> [VisibleElement]

    public init<S: ScrollContentSegment>(_ segment: S) {
        self.segmentID = segment.segmentID
        self.extentImpl = segment.extent(crossAxis:)
        self.visibleElementsImpl = segment.visibleElements(in:segmentOriginY:crossAxis:)
    }

    public func extent(crossAxis: Double) -> Double {
        extentImpl(crossAxis)
    }

    public func visibleElements(
        in localVisibleBand: ClosedRange<Double>,
        segmentOriginY: Double,
        crossAxis: Double
    ) -> [VisibleElement] {
        visibleElementsImpl(localVisibleBand, segmentOriginY, crossAxis)
    }
}

@resultBuilder
public enum ScrollContentBuilder {
    public static func buildBlock(_ components: [AnyScrollContentSegment]...) -> [AnyScrollContentSegment] {
        components.flatMap { $0 }
    }

    public static func buildExpression<S: ScrollContentSegment>(_ expression: S) -> [AnyScrollContentSegment] {
        [AnyScrollContentSegment(expression)]
    }

    public static func buildExpression(_ expression: [AnyScrollContentSegment]) -> [AnyScrollContentSegment] {
        expression
    }

    public static func buildArray(_ components: [[AnyScrollContentSegment]]) -> [AnyScrollContentSegment] {
        components.flatMap { $0 }
    }

    public static func buildOptional(_ component: [AnyScrollContentSegment]?) -> [AnyScrollContentSegment] {
        component ?? []
    }

    public static func buildEither(first component: [AnyScrollContentSegment]) -> [AnyScrollContentSegment] {
        component
    }

    public static func buildEither(second component: [AnyScrollContentSegment]) -> [AnyScrollContentSegment] {
        component
    }
}

public struct ScrollView {
    public var segments: [AnyScrollContentSegment]

    public init(@ScrollContentBuilder content: () -> [AnyScrollContentSegment]) {
        self.segments = content()
    }

    public func layout(viewport: ScrollRect, overscan: Double = 0) -> ScrollLayoutSnapshot {
        precondition(viewport.width >= 0, "ScrollView viewport width must be non-negative")
        precondition(viewport.height >= 0, "ScrollView viewport height must be non-negative")
        precondition(overscan >= 0, "ScrollView overscan must be non-negative")

        let crossAxis = viewport.width
        let visibleMinY = viewport.minY - overscan
        let visibleMaxY = viewport.maxY + overscan
        var cursorY = 0.0
        var visible: [VisibleElement] = []

        for segment in segments {
            let segmentHeight = segment.extent(crossAxis: crossAxis)
            let segmentMinY = cursorY
            let segmentMaxY = cursorY + segmentHeight

            if segmentMaxY > visibleMinY && segmentMinY < visibleMaxY {
                let localMinY = max(0, visibleMinY - segmentMinY)
                let localMaxY = min(segmentHeight, visibleMaxY - segmentMinY)
                visible.append(contentsOf: segment.visibleElements(
                    in: localMinY...localMaxY,
                    segmentOriginY: segmentMinY,
                    crossAxis: crossAxis
                ))
            }

            cursorY += segmentHeight
        }

        return ScrollLayoutSnapshot(
            contentSize: ScrollSize(width: crossAxis, height: cursorY),
            visibleElements: visible
        )
    }
}

public struct EmptyBlock: ScrollContentSegment {
    public var segmentID: ElementID
    public var height: Double
    public var component: ScrollComponent

    public init(id: ElementID, height: Double) {
        precondition(height >= 0, "EmptyBlock height must be non-negative")
        self.segmentID = id
        self.height = height
        self.component = .empty
    }

    public init(
        id: ElementID,
        height: Double,
        @ScrollComponentBuilder content: () -> ScrollComponent
    ) {
        precondition(height >= 0, "EmptyBlock height must be non-negative")
        self.segmentID = id
        self.height = height
        self.component = content()
    }

    public func extent(crossAxis: Double) -> Double {
        height
    }

    public func visibleElements(
        in localVisibleBand: ClosedRange<Double>,
        segmentOriginY: Double,
        crossAxis: Double
    ) -> [VisibleElement] {
        let frame = ScrollRect(x: 0, y: segmentOriginY, width: crossAxis, height: height)
        guard height > 0, frame.intersectsVerticalBand(
            minY: segmentOriginY + localVisibleBand.lowerBound,
            maxY: segmentOriginY + localVisibleBand.upperBound
        ) else {
            return []
        }

        return [
            VisibleElement(
                id: segmentID,
                segmentID: segmentID,
                kind: .emptyBlock,
                index: nil,
                frame: frame,
                component: component
            )
        ]
    }
}

public protocol LazyVStackChildGroupConvertible {
    var lazyVStackChildGroups: [AnyLazyVStackChildGroup] { get }
}

public protocol LazyVGridChildGroupConvertible {
    var lazyVGridChildGroups: [AnyLazyVStackChildGroup] { get }
}

public struct AnyLazyVStackChildGroup: LazyVStackChildGroupConvertible, LazyVGridChildGroupConvertible {
    public let count: Int

    private let elementIDImpl: (ElementID, Int, Int, Int) -> ElementID
    private let dataIDImpl: (Int) -> String?
    private let componentImpl: (Int) -> ScrollComponent

    init(
        count: Int,
        elementID: @escaping (ElementID, Int, Int, Int) -> ElementID,
        dataID: @escaping (Int) -> String?,
        component: @escaping (Int) -> ScrollComponent
    ) {
        precondition(count >= 0, "LazyVStack child group count must be non-negative")
        self.count = count
        self.elementIDImpl = elementID
        self.dataIDImpl = dataID
        self.componentImpl = component
    }

    public var lazyVStackChildGroups: [AnyLazyVStackChildGroup] {
        [self]
    }

    public var lazyVGridChildGroups: [AnyLazyVStackChildGroup] {
        [self]
    }

    func elementID(segmentID: ElementID, groupIndex: Int, childIndex: Int, localIndex: Int) -> ElementID {
        elementIDImpl(segmentID, groupIndex, childIndex, localIndex)
    }

    func dataID(localIndex: Int) -> String? {
        dataIDImpl(localIndex)
    }

    func component(localIndex: Int) -> ScrollComponent {
        componentImpl(localIndex)
    }
}

public struct ForEach<Data: RandomAccessCollection, ID: Hashable>: LazyVStackChildGroupConvertible, LazyVGridChildGroupConvertible {
    public let data: [Data.Element]
    private let id: KeyPath<Data.Element, ID>
    private let content: (Data.Element) -> ScrollComponent

    public init(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ScrollComponentBuilder content: @escaping (Data.Element) -> ScrollComponent
    ) {
        self.data = Array(data)
        self.id = id
        self.content = content
    }

    public var lazyVStackChildGroups: [AnyLazyVStackChildGroup] {
        childGroups
    }

    public var lazyVGridChildGroups: [AnyLazyVStackChildGroup] {
        childGroups
    }

    private var childGroups: [AnyLazyVStackChildGroup] {
        let data = data
        let id = id
        let content = content

        return [
            AnyLazyVStackChildGroup(
                count: data.count,
                elementID: { segmentID, groupIndex, _, localIndex in
                    let valueID = String(describing: data[localIndex][keyPath: id])
                    return segmentID.child("forEach-\(groupIndex).\(valueID)")
                },
                dataID: { localIndex in
                    String(describing: data[localIndex][keyPath: id])
                },
                component: { localIndex in
                    content(data[localIndex])
                }
            )
        ]
    }
}

@resultBuilder
public enum LazyVStackContentBuilder {
    public static func buildBlock() -> [AnyLazyVStackChildGroup] {
        []
    }

    public static func buildBlock(_ components: [AnyLazyVStackChildGroup]...) -> [AnyLazyVStackChildGroup] {
        components.flatMap { $0 }
    }

    public static func buildExpression<G: LazyVStackChildGroupConvertible>(_ expression: G) -> [AnyLazyVStackChildGroup] {
        expression.lazyVStackChildGroups
    }

    public static func buildExpression<C: ScrollComponentConvertible>(_ expression: C) -> [AnyLazyVStackChildGroup] {
        [
            AnyLazyVStackChildGroup(
                count: 1,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("child-\(childIndex)")
                },
                dataID: { _ in nil },
                component: { _ in expression.scrollComponent }
            )
        ]
    }

    public static func buildExpression(_ expression: String) -> [AnyLazyVStackChildGroup] {
        buildExpression(Text(expression))
    }

    public static func buildArray(_ components: [[AnyLazyVStackChildGroup]]) -> [AnyLazyVStackChildGroup] {
        components.flatMap { $0 }
    }

    public static func buildOptional(_ component: [AnyLazyVStackChildGroup]?) -> [AnyLazyVStackChildGroup] {
        component ?? []
    }

    public static func buildEither(first component: [AnyLazyVStackChildGroup]) -> [AnyLazyVStackChildGroup] {
        component
    }

    public static func buildEither(second component: [AnyLazyVStackChildGroup]) -> [AnyLazyVStackChildGroup] {
        component
    }
}

@resultBuilder
public enum LazyVGridContentBuilder {
    public static func buildBlock() -> [AnyLazyVStackChildGroup] {
        []
    }

    public static func buildBlock(_ components: [AnyLazyVStackChildGroup]...) -> [AnyLazyVStackChildGroup] {
        components.flatMap { $0 }
    }

    public static func buildExpression<G: LazyVGridChildGroupConvertible>(_ expression: G) -> [AnyLazyVStackChildGroup] {
        expression.lazyVGridChildGroups
    }

    public static func buildExpression<C: ScrollComponentConvertible>(_ expression: C) -> [AnyLazyVStackChildGroup] {
        [
            AnyLazyVStackChildGroup(
                count: 1,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("child-\(childIndex)")
                },
                dataID: { _ in nil },
                component: { _ in expression.scrollComponent }
            )
        ]
    }

    public static func buildExpression(_ expression: String) -> [AnyLazyVStackChildGroup] {
        buildExpression(Text(expression))
    }

    public static func buildArray(_ components: [[AnyLazyVStackChildGroup]]) -> [AnyLazyVStackChildGroup] {
        components.flatMap { $0 }
    }

    public static func buildOptional(_ component: [AnyLazyVStackChildGroup]?) -> [AnyLazyVStackChildGroup] {
        component ?? []
    }

    public static func buildEither(first component: [AnyLazyVStackChildGroup]) -> [AnyLazyVStackChildGroup] {
        component
    }

    public static func buildEither(second component: [AnyLazyVStackChildGroup]) -> [AnyLazyVStackChildGroup] {
        component
    }
}

public struct LazyVStack: ScrollContentSegment {
    public var segmentID: ElementID
    public var alignment: HorizontalAlignment
    public var itemHeight: Double
    public var spacing: Double
    public var count: Int {
        childGroups.reduce(0) { $0 + $1.count }
    }

    private var childGroups: [AnyLazyVStackChildGroup]

    public init(id: ElementID, count: Int, itemHeight: Double, spacing: Double = 0) {
        precondition(count >= 0, "LazyVStack count must be non-negative")
        precondition(itemHeight >= 0, "LazyVStack itemHeight must be non-negative")
        precondition(spacing >= 0, "LazyVStack spacing must be non-negative")
        self.segmentID = id
        self.alignment = .leading
        self.itemHeight = itemHeight
        self.spacing = spacing
        self.childGroups = [
            AnyLazyVStackChildGroup(
                count: count,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("item-\(childIndex)")
                },
                dataID: { _ in nil },
                component: { _ in .empty }
            )
        ]
    }

    public init(
        id: ElementID,
        count: Int,
        itemHeight: Double,
        spacing: Double = 0,
        @ScrollComponentBuilder content: @escaping (Int) -> ScrollComponent
    ) {
        precondition(count >= 0, "LazyVStack count must be non-negative")
        precondition(itemHeight >= 0, "LazyVStack itemHeight must be non-negative")
        precondition(spacing >= 0, "LazyVStack spacing must be non-negative")
        self.segmentID = id
        self.alignment = .leading
        self.itemHeight = itemHeight
        self.spacing = spacing
        self.childGroups = [
            AnyLazyVStackChildGroup(
                count: count,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("item-\(childIndex)")
                },
                dataID: { _ in nil },
                component: content
            )
        ]
    }

    public init(
        id: ElementID = "lazyVStack",
        alignment: HorizontalAlignment = .leading,
        itemHeight: Double = 44,
        spacing: Double = 0,
        @LazyVStackContentBuilder content: () -> [AnyLazyVStackChildGroup]
    ) {
        precondition(itemHeight >= 0, "LazyVStack itemHeight must be non-negative")
        precondition(spacing >= 0, "LazyVStack spacing must be non-negative")
        self.segmentID = id
        self.alignment = alignment
        self.itemHeight = itemHeight
        self.spacing = spacing
        self.childGroups = content()
    }

    public func extent(crossAxis: Double) -> Double {
        guard count > 0 else { return 0 }
        return Double(count) * itemHeight + Double(count - 1) * spacing
    }

    public func visibleElements(
        in localVisibleBand: ClosedRange<Double>,
        segmentOriginY: Double,
        crossAxis: Double
    ) -> [VisibleElement] {
        guard count > 0, itemHeight > 0 else { return [] }

        let stride = itemHeight + spacing
        let firstCandidate = max(0, Int(floor(localVisibleBand.lowerBound / stride)) - 1)
        let lastCandidate = min(count - 1, Int(floor(localVisibleBand.upperBound / stride)) + 1)
        guard firstCandidate <= lastCandidate else { return [] }

        return (firstCandidate...lastCandidate).compactMap { index in
            let itemY = Double(index) * stride
            guard itemY + itemHeight > localVisibleBand.lowerBound,
                  itemY < localVisibleBand.upperBound else {
                return nil
            }
            let child = child(at: index)

            return VisibleElement(
                id: child.elementID,
                segmentID: segmentID,
                kind: .lazyVStackItem,
                index: index,
                frame: ScrollRect(
                    x: 0,
                    y: segmentOriginY + itemY,
                    width: crossAxis,
                    height: itemHeight
                ),
                component: child.group.component(localIndex: child.localIndex),
                lazyVStackChildMetadata: LazyVStackChildMetadata(
                    childIndex: index,
                    groupIndex: child.groupIndex,
                    localIndex: child.localIndex,
                    dataID: child.group.dataID(localIndex: child.localIndex)
                )
            )
        }
    }

    private func child(at childIndex: Int) -> (
        group: AnyLazyVStackChildGroup,
        groupIndex: Int,
        localIndex: Int,
        elementID: ElementID
    ) {
        var startIndex = 0

        for (groupIndex, group) in childGroups.enumerated() {
            let endIndex = startIndex + group.count
            if childIndex < endIndex {
                let localIndex = childIndex - startIndex
                return (
                    group: group,
                    groupIndex: groupIndex,
                    localIndex: localIndex,
                    elementID: group.elementID(
                        segmentID: segmentID,
                        groupIndex: groupIndex,
                        childIndex: childIndex,
                        localIndex: localIndex
                    )
                )
            }

            startIndex = endIndex
        }

        preconditionFailure("LazyVStack child index is out of range")
    }
}

public enum GridColumns: Equatable {
    case fixed(Int)

    var count: Int {
        switch self {
        case let .fixed(value):
            return value
        }
    }
}

public struct LazyVGrid: ScrollContentSegment {
    public var segmentID: ElementID
    public var columns: GridColumns
    public var itemHeight: Double
    public var rowSpacing: Double
    public var columnSpacing: Double
    public var count: Int {
        childGroups.reduce(0) { $0 + $1.count }
    }

    private var childGroups: [AnyLazyVStackChildGroup]

    public init(
        id: ElementID,
        count: Int,
        columns: GridColumns,
        itemHeight: Double,
        rowSpacing: Double = 0,
        columnSpacing: Double = 0
    ) {
        precondition(count >= 0, "LazyVGrid count must be non-negative")
        precondition(columns.count > 0, "LazyVGrid must have at least one column")
        precondition(itemHeight >= 0, "LazyVGrid itemHeight must be non-negative")
        precondition(rowSpacing >= 0, "LazyVGrid rowSpacing must be non-negative")
        precondition(columnSpacing >= 0, "LazyVGrid columnSpacing must be non-negative")
        self.segmentID = id
        self.columns = columns
        self.itemHeight = itemHeight
        self.rowSpacing = rowSpacing
        self.columnSpacing = columnSpacing
        self.childGroups = [
            AnyLazyVStackChildGroup(
                count: count,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("item-\(childIndex)")
                },
                dataID: { _ in nil },
                component: { _ in .empty }
            )
        ]
    }

    public init(
        id: ElementID,
        count: Int,
        columns: GridColumns,
        itemHeight: Double,
        rowSpacing: Double = 0,
        columnSpacing: Double = 0,
        @ScrollComponentBuilder content: @escaping (Int) -> ScrollComponent
    ) {
        precondition(count >= 0, "LazyVGrid count must be non-negative")
        precondition(columns.count > 0, "LazyVGrid must have at least one column")
        precondition(itemHeight >= 0, "LazyVGrid itemHeight must be non-negative")
        precondition(rowSpacing >= 0, "LazyVGrid rowSpacing must be non-negative")
        precondition(columnSpacing >= 0, "LazyVGrid columnSpacing must be non-negative")
        self.segmentID = id
        self.columns = columns
        self.itemHeight = itemHeight
        self.rowSpacing = rowSpacing
        self.columnSpacing = columnSpacing
        self.childGroups = [
            AnyLazyVStackChildGroup(
                count: count,
                elementID: { segmentID, _, childIndex, _ in
                    segmentID.child("item-\(childIndex)")
                },
                dataID: { _ in nil },
                component: content
            )
        ]
    }

    public init(
        id: ElementID = "lazyVGrid",
        columns: GridColumns,
        itemHeight: Double,
        rowSpacing: Double = 0,
        columnSpacing: Double = 0,
        @LazyVGridContentBuilder content: () -> [AnyLazyVStackChildGroup]
    ) {
        precondition(columns.count > 0, "LazyVGrid must have at least one column")
        precondition(itemHeight >= 0, "LazyVGrid itemHeight must be non-negative")
        precondition(rowSpacing >= 0, "LazyVGrid rowSpacing must be non-negative")
        precondition(columnSpacing >= 0, "LazyVGrid columnSpacing must be non-negative")
        self.segmentID = id
        self.columns = columns
        self.itemHeight = itemHeight
        self.rowSpacing = rowSpacing
        self.columnSpacing = columnSpacing
        self.childGroups = content()
    }

    public func extent(crossAxis: Double) -> Double {
        guard count > 0 else { return 0 }
        let rowCount = Int(ceil(Double(count) / Double(columns.count)))
        return Double(rowCount) * itemHeight + Double(rowCount - 1) * rowSpacing
    }

    public func visibleElements(
        in localVisibleBand: ClosedRange<Double>,
        segmentOriginY: Double,
        crossAxis: Double
    ) -> [VisibleElement] {
        guard count > 0, itemHeight > 0 else { return [] }

        let columnCount = columns.count
        let rowStride = itemHeight + rowSpacing
        let firstRow = max(0, Int(floor(localVisibleBand.lowerBound / rowStride)) - 1)
        let lastRow = min(rowCount - 1, Int(floor(localVisibleBand.upperBound / rowStride)) + 1)
        guard firstRow <= lastRow else { return [] }

        let totalColumnSpacing = Double(columnCount - 1) * columnSpacing
        let itemWidth = max(0, (crossAxis - totalColumnSpacing) / Double(columnCount))

        return (firstRow...lastRow).flatMap { row in
            let rowY = Double(row) * rowStride
            guard rowY + itemHeight > localVisibleBand.lowerBound,
                  rowY < localVisibleBand.upperBound else {
                return [VisibleElement]()
            }

            let rowStartIndex = row * columnCount
            let rowEndIndex = min(count - 1, rowStartIndex + columnCount - 1)
            guard rowStartIndex <= rowEndIndex else { return [] }

            return (rowStartIndex...rowEndIndex).map { index in
                let column = index % columnCount
                let itemX = Double(column) * (itemWidth + columnSpacing)
                let child = child(at: index)

                return VisibleElement(
                    id: child.elementID,
                    segmentID: segmentID,
                    kind: .lazyVGridItem,
                    index: index,
                    frame: ScrollRect(
                        x: itemX,
                        y: segmentOriginY + rowY,
                        width: itemWidth,
                        height: itemHeight
                    ),
                    component: child.group.component(localIndex: child.localIndex),
                    lazyVGridChildMetadata: LazyVGridChildMetadata(
                        childIndex: index,
                        groupIndex: child.groupIndex,
                        localIndex: child.localIndex,
                        dataID: child.group.dataID(localIndex: child.localIndex)
                    )
                )
            }
        }
    }

    private func child(at childIndex: Int) -> (
        group: AnyLazyVStackChildGroup,
        groupIndex: Int,
        localIndex: Int,
        elementID: ElementID
    ) {
        var startIndex = 0

        for (groupIndex, group) in childGroups.enumerated() {
            let endIndex = startIndex + group.count
            if childIndex < endIndex {
                let localIndex = childIndex - startIndex
                return (
                    group: group,
                    groupIndex: groupIndex,
                    localIndex: localIndex,
                    elementID: group.elementID(
                        segmentID: segmentID,
                        groupIndex: groupIndex,
                        childIndex: childIndex,
                        localIndex: localIndex
                    )
                )
            }

            startIndex = endIndex
        }

        preconditionFailure("LazyVGrid child index is out of range")
    }

    private var rowCount: Int {
        guard count > 0 else { return 0 }
        return Int(ceil(Double(count) / Double(columns.count)))
    }
}
