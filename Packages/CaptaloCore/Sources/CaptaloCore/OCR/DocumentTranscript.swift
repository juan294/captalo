import CoreGraphics

/// One recognized container, independent of Vision. Bounds are normalized
/// to the image (0...1), top-left origin, y down.
public struct TranscriptItem: Equatable, Sendable {
    public enum Content: Equatable, Sendable {
        case paragraph(String)
        case list([String])
        case table([[String]])
    }

    public let content: Content
    public let bounds: CGRect

    public init(_ content: Content, bounds: CGRect) {
        self.content = content
        self.bounds = bounds
    }
}

/// Reading order and structure for OCR (plan phase 5, unit 5B): items that
/// span most of the width split the page into bands; within a band, columns
/// read left to right and top to bottom. Tables stay row blocks and list
/// items stay list blocks, so cleanup never flattens them. Vision's tables
/// differ by macOS version, so two layouts are decided here: a table of prose
/// only is a page of columns, and an aligned grid beside short labels is a table.
public enum DocumentTranscript {
    /// Items at least this wide (fraction of the image) span all columns.
    static let fullWidth: CGFloat = 0.6
    /// A paragraph this much inside a table or list repeats its text and is dropped.
    static let containedFraction: CGFloat = 0.9
    /// A paragraph with a cell's own words repeats it when at least this much of it lies in the table.
    static let repeatedFraction: CGFloat = 0.5
    /// A table cell with at least this many words is prose (the measured page has 18 to 23).
    static let proseWords = 15
    /// A header cell has fewer words than this.
    static let headerWords = 8
    /// A grid label has at most this many words, and a grid at least this many rows.
    static let labelWords = 4
    static let gridRows = 3
    /// Cells of one grid column start within this fraction of the image width.
    static let columnAlignment: CGFloat = 0.03

    public static func blocks(_ items: [TranscriptItem]) -> [Block] {
        ordered(items).flatMap(blocks(for:))
    }

    static func ordered(_ raw: [TranscriptItem]) -> [TranscriptItem] {
        func isParagraph(_ item: TranscriptItem) -> Bool {
            if case .paragraph = item.content { true } else { false }
        }
        let structures = raw.filter { !isParagraph($0) }
        let paragraphs = structures.isEmpty ? raw : raw.filter(isParagraph)
        let items = raw.compactMap { item -> TranscriptItem? in
            guard case let .paragraph(text) = item.content else { return refiningMergedTable(item, paragraphs: paragraphs) }
            let repeated = structures.contains { contained(item.bounds, in: $0.bounds) || repeats(text, item.bounds, of: $0) }
            return repeated ? nil : item
        }
        if structures.count == 1, items.count > 1,
           let table = joiningQuestionEndings(structures[0], in: items, paragraphs: paragraphs) {
            return [table]
        }
        guard let (grid, others) = grid(in: items) else { return banded(items) }
        func isBeside(_ item: TranscriptItem) -> Bool {
            item.bounds.minY < grid.bounds.maxY && item.bounds.maxY > grid.bounds.minY
        }
        let beside = others.filter(isBeside)
        let away = others.filter { !isBeside($0) }
        // A grid that spans more than one column splits the page as a wide item does, and the text
        // beside it keeps its column. Any other grid is one more item of its column.
        let neighbors = away.filter { $0.bounds.width < fullWidth }.sorted { $0.bounds.minX < $1.bounds.minX }
        let spanned = columns(leftToRight: neighbors).filter { column in
            column.contains { $0.bounds.minX < grid.bounds.maxX && $0.bounds.maxX > grid.bounds.minX }
        }
        guard spanned.count > 1 else { return banded(others + [grid], neverWide: grid) }
        return banded(away.filter { $0.bounds.midY < grid.bounds.minY }) + banded(beside + [grid], neverWide: grid)
            + banded(away.filter { $0.bounds.midY >= grid.bounds.minY })
    }

    /// Sometimes the last line of a question falls outside Vision's table.
    /// Join it only when the repeated cell text locates the line immediately
    /// above it, and every remaining paragraph completes a question in order.
    private static func joiningQuestionEndings(_ table: TranscriptItem, in items: [TranscriptItem], paragraphs: [TranscriptItem]) -> TranscriptItem? {
        guard case var .table(rows) = table.content, rows.count >= gridRows,
              rows.allSatisfy({ hasAnswer($0) && wordCount($0[0]) >= proseWords }) else { return nil }
        var endings = items.filter { $0 != table }.sorted { $0.bounds.minY < $1.bounds.minY }[...]
        for i in rows.indices where !rows[i][0].hasSuffix("?") {
            guard let end = endings.popFirst(), case let .paragraph(text) = end.content,
                  text.hasSuffix("?"), wordCount(text) <= labelWords,
                  paragraphs.contains(where: {
                      abs($0.bounds.minX - end.bounds.minX) <= columnAlignment &&
                          abs($0.bounds.maxY - end.bounds.minY) < end.bounds.height / 2 &&
                          $0.content == .paragraph(rows[i][0])
                  }) else { return nil }
            rows[i][0] += " " + text
        }
        guard endings.isEmpty else { return nil }
        return TranscriptItem(.table(rows), bounds: table.bounds)
    }

    /// Vision can merge columns in a heading and put all data rows in one row. The individual
    /// paragraphs still have cell positions. Keep the table's bounds for ordering the page.
    private static func refiningMergedTable(_ item: TranscriptItem, paragraphs: [TranscriptItem]) -> TranscriptItem {
        guard case let .table(rows) = item.content, rows.count == 2, rows[0].count > 1,
              rows[0].count == rows[1].count else { return item }
        let minimumCells = gridRows * (rows[0].count + 1)
        guard paragraphs.count >= minimumCells, rows[0].allSatisfy({ wordCount($0) < headerWords }) else { return item }
        let cells = paragraphs.filter { contained($0.bounds, in: item.bounds) }
        guard cells.count >= minimumCells, let (grid, rest) = grid(in: cells, requireSeparateCells: true),
              rest.isEmpty, case let .table(detail) = grid.content, detail[0].count > rows[0].count,
              matchesMergedCells(rows, detail: detail) else { return item }
        return TranscriptItem(grid.content, bounds: item.bounds)
    }

    /// Each reported heading must span whole columns. Joining those columns row by row must
    /// recover its corresponding body cell exactly, apart from line breaks and spacing.
    private static func matchesMergedCells(_ rows: [[String]], detail: [[String]]) -> Bool {
        func words(_ text: String) -> [Substring] { text.split(whereSeparator: \.isWhitespace) }
        var column = 0
        for (heading, body) in zip(rows[0], rows[1]) {
            let start = column
            var remaining = words(heading)[...]
            while !remaining.isEmpty {
                guard column < detail[0].count else { return false }
                let label = words(detail[0][column])
                guard !label.isEmpty, remaining.starts(with: label) else { return false }
                remaining = remaining.dropFirst(label.count)
                column += 1
            }
            let combined = detail.dropFirst().flatMap { $0[start..<column] }.flatMap(words)
            guard start < column, combined == words(body) else { return false }
        }
        return column == detail[0].count
    }

    static func banded(_ items: [TranscriptItem], neverWide: TranscriptItem? = nil) -> [TranscriptItem] {
        let sorted = items.sorted { $0.bounds.minX < $1.bounds.minX }
        let wide = sorted.filter { $0.bounds.width >= fullWidth && $0 != neverWide }
        var narrow = sorted.filter { $0.bounds.width < fullWidth || $0 == neverWide }
        // A sidebar spans the gaps between its entries. A single page number
        // beside a heading does not make an independent column.
        let sidebars: [CGRect] = wide.isEmpty ? [] : columns(leftToRight: narrow).filter { $0.count > 1 }.map { group in
            group.reduce(CGRect.null) { $0.union($1.bounds) }
        }
        var dividers: [TranscriptItem] = []
        for item in wide {
            let rect = item.bounds
            if case .paragraph = item.content, sidebars.contains(where: { other in
                (other.maxX <= rect.minX || other.minX >= rect.maxX) && other.minY < rect.maxY && other.maxY > rect.minY
            }) {
                narrow.append(item)
            } else {
                dividers.append(item)
            }
        }
        if dividers.count != wide.count { narrow.sort { $0.bounds.minX < $1.bounds.minX } }
        // A short centred heading or footer can be the only item joining two
        // columns. Compare the extents on either side without the item itself.
        var leftEdge = -CGFloat.infinity
        var body: [TranscriptItem] = []
        for (index, item) in narrow.enumerated() {
            let rect = item.bounds
            let nextX = index + 1 < narrow.count ? narrow[index + 1].bounds.minX : .infinity
            if case .paragraph = item.content, rect.minX < leftEdge, leftEdge < nextX, rect.maxX > nextX,
               !narrow.contains(where: { $0.bounds != rect && $0.bounds.minY < rect.maxY && $0.bounds.maxY > rect.minY }) {
                dividers.append(item)
            } else {
                leftEdge = max(leftEdge, rect.maxX)
                body.append(item)
            }
        }
        var result: [TranscriptItem] = []
        var bandTop: CGFloat = -.infinity
        for divider in dividers.sorted(by: { $0.bounds.minY < $1.bounds.minY }) + [nil] {
            let bandBottom = divider?.bounds.minY ?? .infinity
            let band = body.filter { $0.bounds.midY >= bandTop && $0.bounds.midY < bandBottom }
            result += readColumns(band)
            if let divider {
                result.append(divider)
                bandTop = max(bandTop, bandBottom)
                if case .paragraph = divider.content {
                    // A standalone label on the same line belongs with the heading.
                    let labels = body.filter { $0.bounds.midY >= bandTop && $0.bounds.midY < divider.bounds.maxY }
                    result += labels
                    bandTop = max(bandTop, divider.bounds.maxY)
                }
            }
        }
        return result
    }

    private static func readColumns(_ band: [TranscriptItem]) -> [TranscriptItem] {
        let groups = columns(leftToRight: band).map { $0.sorted { $0.bounds.minY < $1.bounds.minY } }
        // A page label at the outside right margin belongs beside its left
        // counterpart. Left-aligned column headings stay with their own text.
        if groups.count == 2, groups[0].count > 1, groups[1].count > 1 {
            let left = groups[0][0].bounds, right = groups[1][0].bounds
            let first = groups[0][1].bounds, second = groups[1][1].bounds
            if abs(left.midY - right.midY) < min(left.height, right.height) / 2,
               left.width < first.width, abs(left.minX - first.minX) <= columnAlignment,
               right.minX > second.minX + columnAlignment, abs(right.maxX - second.maxX) <= columnAlignment {
                return [groups[0][0], groups[1][0]] + groups.flatMap { $0.dropFirst() }
            }
        }
        return groups.flatMap { $0 }
    }

    /// With increasing left edges, only the last column can overlap the next item.
    private static func columns(leftToRight items: [TranscriptItem]) -> [[TranscriptItem]] {
        var groups: [[TranscriptItem]] = []
        var right = -CGFloat.infinity
        for item in items {
            if groups.isEmpty || item.bounds.minX > right { groups.append([]) }
            groups[groups.count - 1].append(item)
            right = max(right, item.bounds.maxX)
        }
        return groups
    }

    /// Vision on macOS 26 does not report a borderless table whose cells are sentences. Short labels
    /// down the left, each with the same cells beside it and a sentence in every row below the first,
    /// become one table. Returns the table and the items outside it, or nil.
    static func grid(in items: [TranscriptItem], requireSeparateCells: Bool = false) -> (grid: TranscriptItem, others: [TranscriptItem])? {
        let cells = items.enumerated().compactMap { index, item -> GridCell? in
            guard case let .paragraph(text) = item.content else { return nil }
            return GridCell(index: index, text: text, words: wordCount(text), bounds: item.bounds)
        }
        let byTop = cells.sorted { $0.bounds.minY < $1.bounds.minY }
        let labels = cells.filter { $0.words <= labelWords }.sorted { $0.bounds.minX < $1.bounds.minX }
        var next = 0
        while next < labels.count {
            // One try for each left edge: the labels that start close to the leftmost one left.
            let edge = labels[next].bounds.minX + columnAlignment
            let end = labels[next...].firstIndex { $0.bounds.minX > edge } ?? labels.endIndex
            let column = labels[next..<end]
            next = end
            guard column.count >= gridRows else { continue }
            var rows = column.map { [$0] + $0.cellsBeside(byTop) }
                .filter { $0.count > 1 }
                .sorted { $0[0].bounds.minY < $1[0].bounds.minY }
            guard rows.count >= gridRows, let width = rows.lazy.map(\.count).min(),
                  let finalLabel = rows.last?.first?.bounds else { continue }
            // Prose beside the table can coincide with one row. Require a
            // separate column of prose before excluding that extra cell.
            if !requireSeparateCells, let i = rows.firstIndex(where: { $0.count > width }),
               let extra = rows[i].last, extra.words >= proseWords,
               cells.contains(where: {
                   $0.words >= proseWords && $0.bounds.minY > finalLabel.midY
                       && abs($0.bounds.minX - extra.bounds.minX) <= columnAlignment
               }) {
                rows[i].removeLast()
            }
            let taken = Set(rows.joined().map(\.index))
            guard taken.count == rows.count * width,
                  rows.allSatisfy({ aligned($0, with: rows[0]) }),
                  rows.dropFirst().allSatisfy({ $0.contains { $0.words > labelWords } }) else { continue }
            if requireSeparateCells && !separateCells(rows) { continue }
            let area = rows.joined().reduce(rows[0][0].bounds) { $0.union($1.bounds) }
            let others = items.enumerated().filter { !taken.contains($0.offset) }.map(\.element)
            // Vision can split the last line off just below the final cell,
            // with a small overlap. Keep that paragraph after the table.
            guard let last = rows.last?.last?.bounds else { continue }
            guard !others.contains(where: { item in
                guard area.intersects(item.bounds) else { return false }
                if case .paragraph = item.content, item.bounds.midY > last.maxY,
                   abs(item.bounds.minX - last.minX) <= columnAlignment { return false }
                return true
            }) else { continue }
            return (TranscriptItem(.table(rows.map { $0.map(\.text) }), bounds: area), others)
        }
        return nil
    }

    /// Only override a reported table when separate rows and cells establish the order without ties.
    private static func separateCells(_ rows: [[GridCell]]) -> Bool {
        var previousBottom = -CGFloat.infinity
        for row in rows {
            guard row.allSatisfy({ $0.bounds.minY >= previousBottom }),
                  zip(row, row.dropFirst()).allSatisfy({ $0.bounds.maxX <= $1.bounds.minX }) else { return false }
            previousBottom = row.reduce(previousBottom) { max($0, $1.bounds.maxY) }
        }
        return true
    }

    struct GridCell {
        let index: Int
        let text: String
        let words: Int
        let bounds: CGRect

        /// The cells to the right that start at the same height (within half of the lower one), left to right.
        func cellsBeside(_ byTop: [GridCell]) -> [GridCell] {
            let reach = bounds.height / 2
            var low = 0, high = byTop.count
            while low < high {
                let middle = (low + high) / 2
                if byTop[middle].bounds.minY < bounds.minY - reach { low = middle + 1 } else { high = middle }
            }
            return byTop[low...].prefix { $0.bounds.minY <= bounds.minY + reach }
                .filter {
                    $0.bounds.minX > bounds.maxX
                        && abs($0.bounds.minY - bounds.minY) <= min($0.bounds.height, bounds.height) / 2
                }
                .sorted { $0.bounds.minX < $1.bounds.minX }
        }
    }

    static func aligned(_ row: [GridCell], with first: [GridCell]) -> Bool {
        row.count == first.count && zip(row, first).allSatisfy { abs($0.bounds.minX - $1.bounds.minX) <= columnAlignment }
    }

    private static func hasAnswer(_ row: [String]) -> Bool {
        guard row.count == 2, let last = row[1].last(where: { !$0.isWhitespace }) else { return false }
        return last != "?"
    }

    /// The paragraphs of a page that Vision reported as a table (aligned prose in columns, macOS 26),
    /// column by column. Nil for a table: it has a header row, or a column that is not prose.
    static func pageColumns(_ rows: [[String]]) -> [String]? {
        guard let width = rows.first?.count, width > 1, rows.allSatisfy({ $0.count == width }) else { return nil }
        if rows.count >= gridRows, rows.allSatisfy({ $0[0].hasSuffix("?") && hasAnswer($0) }) {
            return nil
        }
        guard rows[0].contains(where: { wordCount($0) >= headerWords }) else { return nil }
        let columns = (0..<width).map { column in rows.map { $0[column] }.filter { wordCount($0) > 0 } }
        // Prose has at most one short paragraph (a subheading, a last line) in three.
        let isProse = columns.allSatisfy { column in
            let short = column.count { wordCount($0) < proseWords }
            return short < column.count && short <= max(1, column.count / 3)
        }
        return isProse ? columns.flatMap(\.self) : nil
    }

    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: \.isWhitespace).count
    }

    /// A paragraph that lies mostly in a table or list and has the words of one of its cells: Vision's
    /// table can be narrower than its own text.
    static func repeats(_ text: String, _ bounds: CGRect, of structure: TranscriptItem) -> Bool {
        guard overlap(bounds, with: structure.bounds) >= repeatedFraction else { return false }
        let words = text.split(whereSeparator: \.isWhitespace)
        let cells: [String] = switch structure.content {
        case .paragraph: []
        case let .list(items): items
        case let .table(rows): rows.flatMap(\.self)
        }
        return cells.contains { $0.split(whereSeparator: \.isWhitespace) == words }
    }

    static func contained(_ inner: CGRect, in outer: CGRect) -> Bool {
        overlap(inner, with: outer) >= containedFraction
    }

    /// The fraction of `inner` that lies in `outer`.
    static func overlap(_ inner: CGRect, with outer: CGRect) -> CGFloat {
        let shared = inner.intersection(outer)
        guard !shared.isNull, inner.width > 0, inner.height > 0 else { return 0 }
        return (shared.width * shared.height) / (inner.width * inner.height)
    }

    static func blocks(for item: TranscriptItem) -> [Block] {
        switch item.content {
        case let .paragraph(text): [.paragraph(text)]
        case let .list(items): items.map { .listItem($0) }
        case let .table(rows): pageColumns(rows)?.map { .paragraph($0) } ?? rows.map { .tableRow($0) }
        }
    }
}
