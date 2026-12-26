import CoreGraphics
import Testing
@testable import CaptaloCore

@Suite struct DocumentTranscriptTests {
    @Test func overlappingWideHeadingsEmitEachLabelOnce() {
        let items = [paragraph("Title", 0.05, 0.04, 0.70, 0.07), paragraph("Page", 0.90, 0.07, 0.05, 0.02),
                     paragraph("Subtitle", 0.05, 0.06, 0.70, 0.04)]
        #expect(DocumentTranscript.blocks(items.reversed()) == [.paragraph("Title"), .paragraph("Page"), .paragraph("Subtitle")])
    }

    @Test func aPageNumberBesideATitleDoesNotJoinTheBodyColumns() {
        let items = [
            paragraph("Title", 0.05, 0.04, 0.70), paragraph("Page", 0.90, 0.04, 0.05),
            paragraph("Left one", 0.05, 0.15), paragraph("Left two", 0.05, 0.30),
            paragraph("Right one", 0.55, 0.15), paragraph("Right two", 0.55, 0.30),
        ]
        #expect(DocumentTranscript.blocks(items.reversed()) == [
            .paragraph("Title"), .paragraph("Page"), .paragraph("Left one"), .paragraph("Left two"),
            .paragraph("Right one"), .paragraph("Right two"),
        ])
    }

    @Test func aGapInTheSidebarDoesNotSplitTheBody() {
        let items = [paragraph("Map", 0.03, 0.08, 0.11), paragraph("Contact", 0.03, 0.45, 0.11),
                     paragraph("First", 0.27, 0.07, 0.63), paragraph("Middle", 0.27, 0.25, 0.63),
                     paragraph("Last", 0.27, 0.45, 0.63)]
        #expect(DocumentTranscript.blocks(items.reversed()) == [
            .paragraph("Map"), .paragraph("Contact"), .paragraph("First"), .paragraph("Middle"), .paragraph("Last"),
        ])
    }

    @Test(arguments: ["", "  "])
    func aMissingAnswerKeepsTheProseColumns(blank: String) {
        let questions = [alpha, bravo, charlie].map { $0 + " Why?" }
        let rows = [[questions[0], delta], [questions[1], echo], [questions[2], blank]]
        let columns = (questions + [delta, echo]).map(Block.paragraph)
        #expect(DocumentTranscript.blocks([table(rows)]) == columns)
        var split = rows
        split[1][0] = bravo
        let box = CGRect(x: 0.11, y: 0.06, width: 0.80, height: 0.57)
        let items = [TranscriptItem(.table(split), bounds: box),
                     paragraph(bravo, 0.039, 0.304, 0.349, 0.062), paragraph("Why?", 0.041, 0.364, 0.036, 0.023)]
        #expect(DocumentTranscript.blocks(items) == [questions[0], bravo, questions[2], delta, echo, "Why?"].map(Block.paragraph))
    }

    @Test func questionsNeedCompletePairsAndKeepTheirFinalWords() {
        let partial = [alpha, bravo, delta].map { $0 + " Where should we" }
        let answers = [bravo, delta, alpha]
        let rows = zip(partial, answers).map { [$0 + " meet?", $1] }
        let expected = rows.map(Block.tableRow)
        #expect(DocumentTranscript.blocks([table(rows)]) == expected)

        // Vision can report the last line outside the table and repeat the
        // rest of that cell as a paragraph at its actual position.
        let bounds = CGRect(x: 0.188, y: 0.064, width: 0.729, height: 0.583)
        for split in [[0, 1, 2], [1]] {
            var cells = rows
            var parts: [TranscriptItem] = []
            for index in split {
                let top = 0.079 + CGFloat(index) * 0.235
                cells[index][0] = partial[index]
                parts.append(paragraph(partial[index], 0.045, top, 0.362, 0.054))
                parts.append(paragraph("meet?", 0.046, top + 0.052, 0.039, 0.029))
            }
            parts.append(TranscriptItem(.table(cells), bounds: bounds))
            #expect(DocumentTranscript.blocks(parts) == expected)
            #expect(DocumentTranscript.blocks(parts.reversed()) == expected)
        }

        var prose = rows
        prose[1][0] = bravo
        #expect(DocumentTranscript.blocks([table(prose)]) == (prose.map { $0[0] } + answers).map(Block.paragraph))
        let unrelated = paragraph("Where?", 0.02, 0.8, 0.1)
        let statements = zip(partial, answers).map { [$0, $1] }
        #expect(DocumentTranscript.blocks([TranscriptItem(.table(statements), bounds: bounds), unrelated])
            == (partial + answers + ["Where?"]).map(Block.paragraph))
    }

    @Test(arguments: [0.029, 0.050], [-0.002, 0.002])
    func adjacentProseDoesNotJoinTheTable(labelHeight: CGFloat, shift: CGFloat) {
        let table = [
            paragraph("Route", 0.045, 0.074, 0.083, 0.030), paragraph("Schedule", 0.234, 0.074, 0.111, 0.027),
            paragraph("North", 0.046, 0.173, 0.090, 0.030), paragraph("Leaves the pier at noon.", 0.233, 0.173, 0.324, 0.059),
            paragraph("South", 0.045, 0.274, 0.079, labelHeight), paragraph("Returns at six in the evening", 0.234, 0.274, 0.302, 0.029),
        ]
        let column = [
            paragraph(alpha, 0.634, 0.071 + shift, 0.310, 0.090), paragraph(bravo, 0.634, 0.314, 0.314, 0.085),
            paragraph(delta, 0.634, 0.546, 0.314, 0.081),
        ]
        let rows: [Block] = [.tableRow(["Route", "Schedule"]), .tableRow(["North", "Leaves the pier at noon."]),
                             .tableRow(["South", "Returns at six in the evening"])]
        let prose = [alpha, bravo, delta].map(Block.paragraph)
        #expect(DocumentTranscript.blocks(table + column) == rows + prose)
        let tail = paragraph("with the mail on board", 0.234, 0.299, 0.153, 0.032)
        #expect(DocumentTranscript.blocks(([tail] + table + column).reversed()) == rows + [.paragraph("with the mail on board")] + prose)
        #expect(DocumentTranscript.blocks(borderless().reversed()) == [
            .tableRow(["Ferry", "Times", "Payment"]), .tableRow(["North", alpha, delta]), .tableRow(["South", bravo, echo]),
        ])
    }

    @Test(arguments: [-0.004, 0.004])
    func wideBodyStaysBesideSidebar(shift: CGFloat) {
        let items = [
            paragraph("Page title", 0.033, 0.005, 0.90, 0.035),
            paragraph("Overview", 0.033, 0.082, 0.109, 0.031), paragraph("Tickets", 0.033, 0.154, 0.092, 0.031),
            paragraph("Maps", 0.033, 0.226, 0.095, 0.031), paragraph("Contact", 0.033, 0.298, 0.096, 0.032),
            paragraph("Body", 0.267, 0.064 + shift, 0.633, 0.081), paragraph("More", 0.267, 0.223, 0.639, 0.077),
            paragraph("End", 0.269, 0.384, 0.616, 0.059),
        ]
        let expected = ["Page title", "Overview", "Tickets", "Maps", "Contact", "Body", "More", "End"].map(Block.paragraph)
        #expect(DocumentTranscript.blocks(items) == expected)
        #expect(DocumentTranscript.blocks(items.reversed()) == expected)
    }

    @Test(arguments: [-0.004, 0.004])
    func crossingHeadingSeparatesBands(shift: CGFloat) {
        let items = [
            paragraph("A", 0.044, 0.079, 0.411), paragraph("B", 0.046, 0.229, 0.401),
            paragraph("C", 0.515, 0.079, 0.411), paragraph("D", 0.516, 0.229, 0.409),
            paragraph("Section", 0.377 + shift, 0.445, 0.220, 0.032),
            paragraph("F", 0.046, 0.531, 0.409), paragraph("G", 0.045, 0.688, 0.400),
            paragraph("H", 0.516, 0.530, 0.404), paragraph("I", 0.515, 0.684, 0.397),
        ]
        let expected = ["A", "B", "C", "D", "Section", "F", "G", "H", "I"].map(Block.paragraph)
        #expect(DocumentTranscript.blocks(items) == expected)
        #expect(DocumentTranscript.blocks(items.reversed()) == expected)
    }

    @Test(arguments: [-0.002, 0.002])
    func outsidePageLabelsAndCrossingFooter(shift: CGFloat) {
        let items = [
            paragraph("Journal", 0.047, 0.031, 0.074, 0.018), paragraph("Page", 0.853, 0.031 + shift, 0.071, 0.019),
            paragraph("C", 0.045, 0.115, 0.410), paragraph("D", 0.045, 0.294, 0.408), paragraph("E", 0.045, 0.479, 0.382),
            paragraph("F", 0.516, 0.115, 0.410), paragraph("G", 0.514, 0.295, 0.401),
            paragraph("Printed", 0.413 + shift, 0.939, 0.134, 0.018),
        ]
        let expected = ["Journal", "Page", "C", "D", "E", "F", "G", "Printed"].map(Block.paragraph)
        #expect(DocumentTranscript.blocks(items) == expected)
        #expect(DocumentTranscript.blocks(items.reversed()) == expected)
    }

    func paragraph(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 0.4, _ h: CGFloat = 0.05) -> TranscriptItem {
        TranscriptItem(.paragraph(text), bounds: CGRect(x: x, y: y, width: w, height: h))
    }

    @Test func twoColumnsLeftColumnFirst() {
        // Vision may list items row by row across columns; the reader goes down the left column first.
        let items = [paragraph("L1", 0.05, 0.1), paragraph("R1", 0.55, 0.1), paragraph("L2", 0.05, 0.2), paragraph("R2", 0.55, 0.2)]
        #expect(DocumentTranscript.blocks(items) == [.paragraph("L1"), .paragraph("L2"), .paragraph("R1"), .paragraph("R2")])
    }

    @Test func fullWidthTitleAndFooterSplitTheColumns() {
        let items = [
            paragraph("Right", 0.55, 0.3), paragraph("Footer", 0.05, 0.9, 0.9),
            paragraph("Title", 0.05, 0.05, 0.9), paragraph("Left", 0.05, 0.3),
        ]
        #expect(DocumentTranscript.blocks(items) == [.paragraph("Title"), .paragraph("Left"), .paragraph("Right"), .paragraph("Footer")])
    }

    /// A sidebar beside a wide paragraph is still read (after the paragraph).
    @Test func narrowItemBesideWideItemIsKept() {
        let body = paragraph("Body text.", 0.02, 0.2, 0.66, 0.3)
        let side = paragraph("Sidebar.", 0.72, 0.3, 0.26, 0.05)
        #expect(DocumentTranscript.blocks([side, body]) == [.paragraph("Body text."), .paragraph("Sidebar.")])
    }

    @Test func tableRowsStayRowBlocksInOrder() {
        let table = TranscriptItem(.table([["Item", "Price"], ["Milk", "1.20"], ["Bread", "2.10"]]), bounds: CGRect(x: 0.1, y: 0.3, width: 0.5, height: 0.2))
        let items = [paragraph("Total due.", 0.1, 0.6), table, paragraph("Receipt", 0.1, 0.1)]
        #expect(DocumentTranscript.blocks(items) == [
            .paragraph("Receipt"), .tableRow(["Item", "Price"]), .tableRow(["Milk", "1.20"]), .tableRow(["Bread", "2.10"]), .paragraph("Total due."),
        ])
    }

    @Test func listItemsStayListBlocks() {
        let list = TranscriptItem(.list(["milk", "bread"]), bounds: CGRect(x: 0.1, y: 0.2, width: 0.3, height: 0.1))
        #expect(DocumentTranscript.blocks([list]) == [.listItem("milk"), .listItem("bread")])
    }

    @Test func paragraphsInsideTablesAreNotRepeated() {
        let table = TranscriptItem(.table([["a", "b"]]), bounds: CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.2))
        let inside = paragraph("a b", 0.15, 0.12, 0.3, 0.05)
        #expect(DocumentTranscript.blocks([table, inside]) == [.tableRow(["a", "b"])])
    }

    /// macOS 27 reports a table that is narrower than the text in its cells (x 0.03 to 0.77, cell text to 0.90).
    @Test func aCellWiderThanItsTableIsNotRepeated() {
        let definition = "The stone edge where the ferry ties up and the carts wait for the crates."
        let table = TranscriptItem(.table([["Quay", definition], ["Valve", "Glass."]]), bounds: CGRect(x: 0.03, y: 0.07, width: 0.74, height: 0.64))
        let list = TranscriptItem(.list(["Bring cash."]), bounds: CGRect(x: 0.03, y: 0.8, width: 0.2, height: 0.05))
        let items = [table, list, paragraph(definition.replacingOccurrences(of: " ferry", with: "\nferry"), 0.26, 0.12, 0.64, 0.06),
                     paragraph("Bring cash.", 0.05, 0.8, 0.3, 0.05)]
        #expect(DocumentTranscript.blocks(items) == [.tableRow(["Quay", definition]), .tableRow(["Valve", "Glass."]), .listItem("Bring cash.")])
    }

    /// The same words elsewhere on the page, or other words that overlap the table, are still read.
    @Test func textThatIsNotTheTablesOwnIsKept() {
        let table = TranscriptItem(.table([["Quay", "Edge"], ["Valve", "Glass"]]), bounds: CGRect(x: 0.05, y: 0.3, width: 0.5, height: 0.2))
        #expect(DocumentTranscript.blocks([table, paragraph("Quay", 0.05, 0.7, 0.1, 0.05)]).last == .paragraph("Quay"))
        #expect(DocumentTranscript.blocks([table, paragraph("A note in the margin", 0.45, 0.35, 0.4, 0.05)]).last == .paragraph("A note in the margin"))
    }

    @Test func blocksFeedTextPreparationWithoutFlattening() {
        let table = TranscriptItem(.table([["Name", "Age"], ["Ann", "30"]]), bounds: CGRect(x: 0.1, y: 0.1, width: 0.5, height: 0.2))
        let paragraphs = Array(TextPreparer.prepare(DocumentTranscript.blocks([table]), source: .ocr).map(\.sentences))
        #expect(paragraphs == [["Name, Age"], ["Ann, 30"]])
    }

    // MARK: Layouts measured with Vision on macOS 26.7.2 (2026-11-25)

    // The words of Fixtures/ocr-two-column.png: 15 to 22 for each paragraph.
    let alpha = "Alpha. The market opens at six, an hour before the first ferry leaves the quay and the bakers arrive with their carts."
    let bravo = "Bravo. Marta has run the vegetable stall for nineteen years and keeps a small notebook in her apron pocket."
    let charlie = "Charlie. By noon the square is crowded, and the fishmonger tells the same joke to everyone who will listen."
    let delta = "Delta. Behind the market two friends repair old radios on a bench covered with valves, screws and wire."
    let echo = "Echo. The last ferry leaves at six in the evening, and the captain still enjoys the slow turn into the harbour."

    func table(_ rows: [[String]]) -> TranscriptItem {
        TranscriptItem(.table(rows), bounds: CGRect(x: 0.05, y: 0.13, width: 0.9, height: 0.68))
    }

    func isRows(_ rows: [[String]]) -> Bool {
        DocumentTranscript.blocks([table(rows)]) == rows.map { .tableRow($0) }
    }

    /// macOS 26 reports aligned prose blocks in two columns as a table; macOS 27 reports paragraphs.
    @Test func proseColumnsReportedAsATableReadColumnByColumn() {
        let title = paragraph("Notes from the harbour market", 0.05, 0.06, 0.38, 0.04)
        #expect(DocumentTranscript.blocks([table([[alpha, delta], [bravo, echo], [charlie, ""]]), title]) == [
            .paragraph("Notes from the harbour market"), .paragraph(alpha), .paragraph(bravo), .paragraph(charlie),
            .paragraph(delta), .paragraph(echo),
        ])
    }

    /// A subheading or a short last paragraph does not make a page a table.
    @Test func aShortParagraphInAProseColumnReadsWithItsColumn() {
        #expect(DocumentTranscript.blocks([table([[alpha, delta], [bravo, "He laughed."]])]) == [
            .paragraph(alpha), .paragraph(bravo), .paragraph(delta), .paragraph("He laughed."),
        ])
    }

    @Test func proseTablesWithAHeaderOrLabelsKeepTheirRows() {
        #expect(isRows([["What people ask", "What we answer"], [alpha, delta], [bravo, echo], [charlie, delta]]), "header row")
        #expect(isRows([["North", alpha], ["South", bravo], ["West", charlie]]), "label column")
        #expect(isRows([[alpha, "North"], [bravo, "South"], [charlie, "West"]]), "label column at the right")
        #expect(isRows([["How do I pay on the ferry?", alpha], ["When does the last ferry leave?", echo]]), "questions are not prose")
        #expect(isRows([["", "What we answer"], [alpha, delta], [bravo, echo]]), "header with an empty corner")
    }

    @Test func tablesOfShortSentencesKeepTheirRows() {
        // Nine to twelve words for each cell: a ruled list of questions and answers.
        #expect(isRows([["Can I bring a bicycle on the ferry in the summer?", "Yes, if there is room on deck after the cars."],
                        ["Where do I buy a ticket when the kiosk is closed?", "Pay the crew on board, in cash or by card."]]))
    }

    @Test func proseTablesThatAreNotColumnsKeepTheirRows() {
        // One column, an uneven row, no text at all, and no text in one column.
        for rows in [[[alpha], [bravo]], [[alpha, delta], [bravo]], [["", ""], ["", ""]], [[alpha, ""], [bravo, ""]]] {
            #expect(isRows(rows))
        }
    }

    @Test func proseStartsAtFifteenWords() {
        let fifteen = "Fifteen words are enough here to count as the prose of a page of columns"
        let fourteen = "Fourteen words are too few here to count as prose of a page column"
        #expect(fifteen.split(separator: " ").count == 15 && fourteen.split(separator: " ").count == 14)
        #expect(!isRows([[fifteen, fifteen], [fifteen, fifteen]]))
        #expect(isRows([[fourteen, fifteen], [fourteen, fifteen]]))
    }

    /// macOS 26 does not report a borderless table of terms; macOS 27 does.
    @Test func termsBesideDefinitionsReadRowByRow() {
        let items = [
            paragraph("Quay", 0.05, 0.12, 0.05, 0.05), paragraph("Valve", 0.05, 0.38, 0.06, 0.04), paragraph("Stall", 0.05, 0.63, 0.05, 0.05),
            paragraph("The stone edge where the ferry ties up.", 0.26, 0.12, 0.64, 0.05),
            paragraph("A glass part of an old radio.", 0.26, 0.37, 0.52, 0.06),
            paragraph("A table with a roof.", 0.27, 0.63, 0.47, 0.06),
        ]
        #expect(DocumentTranscript.blocks(items) == [
            .tableRow(["Quay", "The stone edge where the ferry ties up."]), .tableRow(["Valve", "A glass part of an old radio."]),
            .tableRow(["Stall", "A table with a roof."]),
        ])
    }

    func borderless() -> [TranscriptItem] {
        [
            paragraph("Ferry", 0.07, 0.14, 0.05, 0.05), paragraph("North", 0.07, 0.25, 0.04, 0.04), paragraph("South", 0.07, 0.53, 0.05, 0.03),
            paragraph("Times", 0.28, 0.14, 0.06, 0.04), paragraph(alpha, 0.27, 0.25, 0.31, 0.09), paragraph(bravo, 0.27, 0.53, 0.28, 0.08),
            paragraph("Payment", 0.61, 0.14, 0.10, 0.05), paragraph(delta, 0.61, 0.25, 0.26, 0.08), paragraph(echo, 0.61, 0.53, 0.26, 0.08),
        ]
    }

    @Test func borderlessTableWithLabelsReadsRowByRow() {
        #expect(DocumentTranscript.blocks(borderless()) == [
            .tableRow(["Ferry", "Times", "Payment"]), .tableRow(["North", alpha, delta]), .tableRow(["South", bravo, echo]),
        ])
    }

    /// Preview at 2x on macOS 27.2.1. Vision returned all nine paragraphs and a table with merged cells.
    private let ferryRows = [
        ["Ferry", "Times", "Payment"],
        ["North", "Alpha. Boats leave at six and return at noon with the catch.", "Delta. Bring cash, because the kiosk takes no cards at all."],
        ["South", "Bravo. Boats leave at nine and carry only passengers and post.", "Echo. Buy the ticket online and show the code at the gate."],
    ]

    private var ferryCells: [TranscriptItem] {
        [
            paragraph("Ferry", 0.060, 0.153, 0.060, 0.051), paragraph("Times", 0.276, 0.154, 0.067, 0.044),
            paragraph("Payment", 0.615, 0.159, 0.092, 0.040), paragraph("North", 0.061, 0.265, 0.051, 0.041),
            paragraph(ferryRows[1][1], 0.276, 0.265, 0.301, 0.077), paragraph("South", 0.060, 0.524, 0.055, 0.041),
            paragraph(ferryRows[2][1], 0.278, 0.524, 0.270, 0.080), paragraph(ferryRows[1][2], 0.612, 0.269, 0.258, 0.071),
            paragraph(ferryRows[2][2], 0.613, 0.529, 0.261, 0.077),
        ]
    }

    private var mergedFerry: [[String]] {
        [
            ["Ferry Times", "Payment"],
            ["North \(ferryRows[1][1])\nSouth \(ferryRows[2][1])", "\(ferryRows[1][2])\n\(ferryRows[2][2])"],
        ]
    }

    private func ferryTable(_ rows: [[String]]) -> TranscriptItem {
        TranscriptItem(.table(rows), bounds: CGRect(x: 0.063, y: 0.147, width: 0.817, height: 0.662))
    }

    @Test func mergedTableKeepsEachPaymentWithItsRoute() {
        let items = ferryCells + [ferryTable(mergedFerry)]
        let expected = ferryRows.map(Block.tableRow)
        #expect(DocumentTranscript.blocks(items) == expected)
        #expect(DocumentTranscript.blocks(items.reversed()) == expected)
    }

    @Test(arguments: [
        ">30 minutes late requires a new ticket.",
        ">= $30 qualifies for free parking.",
        "- $30 applies to each returned ticket.",
        "> € 30 requires a card payment.",
        ">= USD 30 qualifies for free parking.",
        "- USD 30 applies to each returned ticket.",
        "> US$30 requires a card payment.",
        ">= USD\n30 qualifies for free parking.",
        "- USD\n30 applies to each returned ticket.",
        ">=\n€ 30 requires a card payment.",
    ])
    func splittingACellKeepsTheComparisonInPreparedSpeech(_ condition: String) {
        var cells = ferryCells
        cells[4] = TranscriptItem(.paragraph(condition), bounds: cells[4].bounds)
        var reported = mergedFerry
        let unwrapped = condition.replacingOccurrences(of: "\n", with: " ")
        reported[1][0] = "North \(unwrapped)\nSouth \(ferryRows[2][1])"
        let blocks = DocumentTranscript.blocks(cells + [ferryTable(reported)])
        var expected = ferryRows
        expected[1][1] = condition
        #expect(blocks == expected.map(Block.tableRow))
        let north = TextPreparer.units(for: .document(blocks)).filter { $0.paragraphID == 1 }
        #expect(north.map(\.text).joined(separator: " ").contains("North, \(unwrapped)"))
    }

    @Test func mergedTableRequiresCompleteAlignedCells() {
        let reported = ferryTable(mergedFerry)
        let expected = mergedFerry.map(Block.tableRow)
        #expect(DocumentTranscript.blocks(ferryCells.dropLast() + [reported]) == expected)
        var shifted = ferryCells
        shifted[6] = paragraph(ferryRows[2][1], 0.278, 0.610, 0.270, 0.080)
        #expect(DocumentTranscript.blocks(shifted + [reported]) == expected)
        #expect(DocumentTranscript.blocks(ferryCells + [paragraph("Extra", 0.4, 0.4, 0.1), reported]) == expected)
        // Inside the reported table, but below the grid. Every paragraph has to belong to a cell.
        #expect(DocumentTranscript.blocks(ferryCells + [paragraph("Extra", 0.4, 0.70, 0.1), reported]) == expected)
    }

    @Test func overlappingCellsDoNotOverrideTheReportedTable() {
        let reported = ferryTable(mergedFerry)
        let expected = mergedFerry.map(Block.tableRow)
        var coincident = ferryCells
        for (time, payment) in [(1, 2), (4, 7), (6, 8)] {
            coincident[payment] = TranscriptItem(coincident[payment].content, bounds: coincident[time].bounds)
        }
        var wide = ferryCells
        wide[4] = paragraph(ferryRows[1][1], 0.276, 0.265, 0.35, 0.077)
        var tall = ferryCells
        tall[4] = paragraph(ferryRows[1][1], 0.276, 0.265, 0.301, 0.28)
        for cells in [coincident, wide, tall] {
            #expect(DocumentTranscript.blocks(cells + [reported]) == expected)
            #expect(DocumentTranscript.blocks([reported] + cells.reversed()) == expected)
        }
    }

    @Test func conflictingCellsDoNotOverrideTheReportedTable() {
        var changed = mergedFerry
        changed[1][1] += " No checks."
        var swapped = mergedFerry
        swapped[1].swapAt(0, 1)
        var reversedPayments = mergedFerry
        reversedPayments[1][1] = "\(ferryRows[2][2])\n\(ferryRows[1][2])"
        var differentHeading = mergedFerry
        differentHeading[0][0] = "Ferry Dates"
        var ragged = mergedFerry
        ragged[1].append("Additional terms")
        for rows in [changed, swapped, reversedPayments, differentHeading, ragged, ferryRows] {
            #expect(DocumentTranscript.blocks(ferryCells + [ferryTable(rows)]) == rows.map(Block.tableRow))
        }
    }

    @Test func refinedTableStaysBetweenItsHeadingAndFooter() {
        let heading = paragraph("Departures", 0.1, 0.05)
        let footer = paragraph("Payment", 0.1, 0.91)
        let items = [footer, ferryTable(mergedFerry), heading] + ferryCells
        #expect(DocumentTranscript.blocks(items) == [.paragraph("Departures")] + ferryRows.map(Block.tableRow) + [.paragraph("Payment")])
    }

    @Test func eachTableUsesOnlyItsOwnParagraphs() {
        let rows = [["Ferry Times", "Payment"], ["West at noon", "Cards only"]]
        let other = TranscriptItem(.table(rows), bounds: CGRect(x: 0.06, y: 0.84, width: 0.82, height: 0.15))
        let items = [other, ferryTable(mergedFerry)] + ferryCells
        #expect(DocumentTranscript.blocks(items) == (ferryRows + rows).map(Block.tableRow))
    }

    @Test func textAroundABorderlessTableKeepsItsPlace() {
        let items = [paragraph("After the table.", 0.07, 0.8), paragraph("Before the table.", 0.07, 0.03)] + borderless()
        let blocks = DocumentTranscript.blocks(items)
        #expect(blocks.first == .paragraph("Before the table."))
        #expect(blocks.last == .paragraph("After the table."))
        #expect(blocks.count == 5)
    }

    /// Each change breaks one property of the grid, so the columns are read down as before.
    @Test func alignedTextThatIsNotAGridReadsColumnByColumn() {
        func columnOrder(_ items: [TranscriptItem]) -> Bool {
            !DocumentTranscript.blocks(items).contains { if case .tableRow = $0 { true } else { false } }
        }
        #expect(columnOrder(borderless().filter { $0.bounds.minY < 0.5 }), "two rows are not a table")
        var long = borderless()
        long[1] = paragraph("North pier and south pier", 0.07, 0.25, 0.04, 0.04)
        #expect(columnOrder(long), "a label has at most four words")
        var shifted = borderless()
        shifted[4] = paragraph(alpha, 0.27, 0.29, 0.31, 0.09)
        #expect(columnOrder(shifted), "cells of a row start at the same height")
        var missing = borderless()
        missing.remove(at: 8)
        #expect(columnOrder(missing), "every row has the same columns")
        var indented = borderless()
        indented[4] = paragraph(alpha, 0.36, 0.25, 0.22, 0.09)
        #expect(columnOrder(indented), "cells of a column start at the same place")
        #expect(columnOrder(borderless() + [paragraph("A stray line.", 0.3, 0.42, 0.2, 0.03)]), "nothing else lies inside the grid")
        var shared = borderless()
        shared.append(paragraph("Dock", 0.07, 0.255, 0.05, 0.04))
        #expect(columnOrder(shared), "two labels never share a cell")
    }

    @Test func pagesThatMacOS26AndLaterReportAsParagraphsKeepTheirColumns() {
        let three = [paragraph(alpha, 0.03, 0.11, 0.28, 0.32), paragraph(delta, 0.36, 0.11, 0.28, 0.32), paragraph(echo, 0.69, 0.11, 0.28, 0.24)]
        #expect(DocumentTranscript.blocks(three) == [.paragraph(alpha), .paragraph(delta), .paragraph(echo)])
        let ragged = [paragraph(alpha, 0.04, 0.07, 0.44, 0.2), paragraph(bravo, 0.04, 0.47, 0.43, 0.17),
                      paragraph(delta, 0.51, 0.07, 0.44, 0.17), paragraph(echo, 0.51, 0.36, 0.44, 0.2)]
        #expect(DocumentTranscript.blocks(ragged) == [.paragraph(alpha), .paragraph(bravo), .paragraph(delta), .paragraph(echo)])
    }

    /// Cards: a short heading above each column of prose is not a label column.
    @Test func headingsAboveColumnsStayWithTheirColumn() {
        let items = [
            paragraph("First", 0.05, 0.1, 0.1, 0.04), paragraph(alpha, 0.05, 0.2, 0.4, 0.1), paragraph(bravo, 0.05, 0.4, 0.4, 0.1),
            paragraph("Second", 0.55, 0.1, 0.1, 0.04), paragraph(delta, 0.55, 0.2, 0.4, 0.1), paragraph(echo, 0.55, 0.4, 0.4, 0.1),
        ]
        #expect(DocumentTranscript.blocks(items) == [
            .paragraph("First"), .paragraph(alpha), .paragraph(bravo), .paragraph("Second"), .paragraph(delta), .paragraph(echo),
        ])
    }

    /// Two short lists beside each other, with one long line each: every row needs a sentence.
    @Test func independentShortColumnsStayColumns() {
        let pros = ["Pros", "Fast on long files", "Cheap to run", "Easy to repair"]
        let cons = ["Cons", "Loud when the machine is busy all day", "Heavy", "Sold in only one colour this year"]
        let items = (0..<4).flatMap { row in
            [paragraph(pros[row], 0.05, 0.1 + CGFloat(row) * 0.15, 0.2, 0.04), paragraph(cons[row], 0.55, 0.1 + CGFloat(row) * 0.15, 0.3, 0.04)]
        }
        #expect(DocumentTranscript.blocks(items) == (pros + cons).map { .paragraph($0) })
    }

    /// Text without spaces counts as one word; it must not turn a page of columns into rows.
    @Test func columnsWithoutSpacesStayColumns() {
        let items = (0..<3).flatMap { row in
            [paragraph("左\(row)", 0.05, 0.1 + CGFloat(row) * 0.25, 0.4, 0.1), paragraph("右\(row)", 0.55, 0.1 + CGFloat(row) * 0.25, 0.4, 0.1)]
        }
        #expect(DocumentTranscript.blocks(items) == ["左0", "左1", "左2", "右0", "右1", "右2"].map { .paragraph($0) })
    }

    func terms(x: CGFloat = 0.05, cellX: CGFloat = 0.26, cellWidth: CGFloat = 0.64) -> [TranscriptItem] {
        ["Quay", "Valve", "Stall"].enumerated().flatMap { row, label in
            [paragraph(label, x, 0.2 + CGFloat(row) * 0.1, 0.05, 0.05), paragraph("\(label) has a definition of some length.", cellX, 0.2 + CGFloat(row) * 0.1, cellWidth, 0.05)]
        }
    }

    let termRows: [Block] = ["Quay", "Valve", "Stall"].map { .tableRow([$0, "\($0) has a definition of some length."]) }

    @Test func aNoteBesideAGridKeepsItsColumn() {
        let left = paragraph("A note at the left edge of the page.", 0.02, 0.22, 0.1, 0.2)
        #expect(DocumentTranscript.blocks([left] + terms(x: 0.2, cellX: 0.3, cellWidth: 0.65)) == [.paragraph("A note at the left edge of the page.")] + termRows)
        let right = paragraph("A note at the right edge of the page.", 0.8, 0.1, 0.15, 0.3)
        #expect(DocumentTranscript.blocks([right] + terms(cellX: 0.2, cellWidth: 0.5)) == termRows + [.paragraph("A note at the right edge of the page.")])
    }

    @Test func columnsBelowAndAboveAGridStayColumns() {
        func columns(_ y: CGFloat, _ name: String) -> [TranscriptItem] {
            [paragraph("LEFT1 in the columns \(name)", 0.05, y, 0.22), paragraph("RIGHT1 in the columns \(name)", 0.32, y, 0.22),
             paragraph("LEFT2 in the columns \(name)", 0.05, y + 0.06, 0.22), paragraph("RIGHT2 in the columns \(name)", 0.32, y + 0.06, 0.22)]
        }
        func order(_ name: String) -> [Block] {
            ["LEFT1", "LEFT2", "RIGHT1", "RIGHT2"].map { .paragraph("\($0) in the columns \(name)") }
        }
        let items = columns(0.6, "below") + terms(cellX: 0.32, cellWidth: 0.2) + columns(0.02, "above")
        #expect(DocumentTranscript.blocks(items) == order("above") + termRows + order("below"))
    }

    /// The order of Vision's items, and equal bounds, never lose or reorder text.
    @Test func gridDoesNotDependOnItemOrderOrUniqueBounds() {
        let expected = DocumentTranscript.blocks(borderless())
        #expect(DocumentTranscript.blocks(borderless().reversed()) == expected)
        let twin = paragraph("Twin", 0.05, 0.9, 0.1, 0.03)
        let blocks = DocumentTranscript.blocks(borderless() + [twin, paragraph("Other", 0.05, 0.9, 0.1, 0.03)])
        #expect(blocks.prefix(3) == expected.prefix(3))
        #expect(Set([blocks[3], blocks[4]].map(\.plainText)) == ["Twin", "Other"])
        var copy = borderless()
        copy.append(paragraph("A copy with a cell's bounds", 0.27, 0.25, 0.31, 0.09))
        #expect(DocumentTranscript.blocks(copy).contains { $0.plainText.contains("A copy with a cell's bounds") })
    }

    /// The limits that the rules state.
    @Test func gridLimits() {
        func rows(label: String, shift: CGFloat) -> Int {
            var items = borderless()
            items[1] = paragraph(label, 0.07 + shift, 0.25, 0.04, 0.04)
            return DocumentTranscript.blocks(items).filter { if case .tableRow = $0 { true } else { false } }.count
        }
        #expect(rows(label: "North pier south pier", shift: 0) == 3, "four words")
        #expect(rows(label: "North", shift: 0.029) == 3, "within three hundredths of the width")
        #expect(rows(label: "North", shift: 0.031) == 0)
    }

    /// A column of many short lines (a file list) is read without a noticeable delay.
    @Test(.timeLimit(.minutes(1))) func largePagesStayFast() {
        let items = (0..<1600).flatMap { row in
            [paragraph("name \(row)", 0.05, CGFloat(row) * 0.0006, 0.2, 0.0004), paragraph("size \(row) kilobytes of text in it", 0.5, CGFloat(row) * 0.0006 + 0.0003, 0.3, 0.0004)]
        }
        let start = ContinuousClock.now
        #expect(DocumentTranscript.blocks(items).count == 3200)
        #expect(start.duration(to: .now) < .seconds(2))
    }

    @Test func aWordThatOnlyTouchesATableIsKept() {
        let prices = TranscriptItem(.table([["Item", "Price"], ["Milk", "1.20"]]), bounds: CGRect(x: 0.1, y: 0.3, width: 0.5, height: 0.2))
        #expect(DocumentTranscript.blocks([prices, paragraph("Price", 0.4, 0.262, 0.1, 0.04)]).first == .paragraph("Price"))
    }

    /// A cell starts to the right of its label, not above or inside it.
    @Test func aCellOverItsLabelIsNotBesideIt() {
        var items = terms()
        for row in 0..<3 { items[row * 2] = paragraph(["Quay", "Valve", "Stall"][row], 0.05, 0.2 + CGFloat(row) * 0.1, 0.3, 0.05) }
        #expect(!DocumentTranscript.blocks(items).contains { if case .tableRow = $0 { true } else { false } })
    }

    /// A note beside the last rows only is still beside the grid.
    @Test func aNoteBesideTheLastRowsKeepsItsColumn() {
        let left = paragraph("A note at the left edge of the page.", 0.02, 0.36, 0.1, 0.2)
        let blocks = DocumentTranscript.blocks([left] + terms(x: 0.2, cellX: 0.3, cellWidth: 0.65))
        #expect(blocks == [.paragraph("A note at the left edge of the page.")] + termRows)
    }

    // MARK: Second review

    @Test func aColumnWithManyShortAnswersKeepsItsRows() {
        #expect(isRows([[alpha, "Yes."], [bravo, delta], [charlie, "Agreed."], [echo, delta]]))
        // One short cell in three is a short paragraph; two are answers.
        #expect(!isRows([[alpha, "Yes."], [bravo, delta], [charlie, echo]]))
        #expect(isRows([[alpha, "Yes."], [bravo, delta], [charlie, "No."]]))
    }

    @Test func aHeaderRowHasFewerThanEightWordsInEveryCell() {
        let seven = "A header cell may have seven words"
        let eight = "A cell with eight words is not header"
        #expect(seven.split(separator: " ").count == 7 && eight.split(separator: " ").count == 8)
        #expect(isRows([[seven, seven], [alpha, delta], [bravo, echo]]))
        #expect(!isRows([[eight, seven], [alpha, delta], [bravo, echo]]))
        #expect(!isRows([["Morning", delta], [alpha, echo], [bravo, delta]]))
    }

    /// A left column with prose above a narrow grid, and a right column that ends above the grid.
    @Test func aNarrowGridStaysInItsColumn() {
        let left = paragraph("Prose of the left column above the grid.", 0.05, 0.02, 0.4, 0.1)
        let right = paragraph("Prose of the right column, shorter than the left one.", 0.55, 0.02, 0.4, 0.12)
        let grid = terms(cellX: 0.2, cellWidth: 0.25)
        #expect(DocumentTranscript.blocks([right, left] + grid)
            == [.paragraph("Prose of the left column above the grid.")] + termRows + [.paragraph("Prose of the right column, shorter than the left one.")])
        let below = [paragraph("More prose of the left column below.", 0.05, 0.6, 0.4, 0.1), paragraph("More prose of the right column below.", 0.55, 0.6, 0.4, 0.1)]
        #expect(DocumentTranscript.blocks([right, left] + grid + below)
            == [.paragraph("Prose of the left column above the grid.")] + termRows + [
                .paragraph("More prose of the left column below."),
                .paragraph("Prose of the right column, shorter than the left one."), .paragraph("More prose of the right column below."),
            ])
    }

    @Test func columnsBelowAWideGridWithANoteBesideItStayColumns() {
        let note = paragraph("A note at the left edge.", 0.01, 0.22, 0.1, 0.1)
        let columns = [paragraph("LEFT1 in the columns below", 0.05, 0.6, 0.3), paragraph("RIGHT1 in the columns below", 0.55, 0.6, 0.3),
                       paragraph("LEFT2 in the columns below", 0.05, 0.7, 0.3), paragraph("RIGHT2 in the columns below", 0.55, 0.7, 0.3)]
        #expect(DocumentTranscript.blocks(columns + [note] + terms(x: 0.2, cellX: 0.3, cellWidth: 0.65))
            == [.paragraph("A note at the left edge.")] + termRows
            + ["LEFT1", "LEFT2", "RIGHT1", "RIGHT2"].map { .paragraph("\($0) in the columns below") })
    }

    /// A sidebar of several notes beside a heading and a wide grid stays one column.
    @Test func aSidebarBesideAWideGridIsNotTorn() {
        let notes = ["First note in the sidebar.", "Second note in the sidebar.", "Third note in the sidebar."]
        let sidebar = [paragraph(notes[0], 0.02, 0.02, 0.2, 0.1), paragraph(notes[1], 0.02, 0.25, 0.2, 0.1), paragraph(notes[2], 0.02, 0.7, 0.2, 0.1)]
        let heading = paragraph("Words of the harbour", 0.28, 0.05, 0.3, 0.05)
        #expect(DocumentTranscript.blocks([heading] + terms(x: 0.28, cellX: 0.4, cellWidth: 0.55) + sidebar)
            == notes.map { .paragraph($0) } + [.paragraph("Words of the harbour")] + termRows)
    }

    @Test func twoShortParagraphsInSixStillMakeAPage() {
        let left = [alpha, bravo, charlie, delta, echo, alpha]
        #expect(!isRows([[left[0], "He laughed."], [left[1], delta], [left[2], echo], [left[3], "So did she."], [left[4], alpha], [left[5], bravo]]))
    }

    @Test func aWordThatIsLessThanHalfInsideATableIsKept() {
        let prices = TranscriptItem(.table([["Item", "Price"], ["Milk", "1.20"]]), bounds: CGRect(x: 0.1, y: 0.3, width: 0.5, height: 0.2))
        #expect(DocumentTranscript.blocks([prices, paragraph("Price", 0.4, 0.276, 0.1, 0.04)]).first == .paragraph("Price"))
        #expect(DocumentTranscript.blocks([prices, paragraph("Price", 0.4, 0.284, 0.1, 0.04)]) == [.tableRow(["Item", "Price"]), .tableRow(["Milk", "1.20"])])
    }
}
