import Foundation
import Testing
@testable import CaptaloCore

/// Positive and negative fixture per cleanup rule (owner decision 7).
@Suite struct TextPreparerTests {
    func spoken(_ text: String, source: TextSource = .selection) -> [[String]] {
        let blocks: [Block] = source == .selection ? Array(TextPreparer.blocks(fromSelection: text)) : [.paragraph(text)]
        return TextPreparer.prepare(blocks, source: source).map(\.sentences)
    }

    func flat(_ text: String, source: TextSource = .selection) -> String {
        spoken(text, source: source).flatMap { $0 }.joined(separator: " ")
    }

    @Test func markdownEmphasisNotSpoken() {
        #expect(flat("**Hello there**") == "Hello there") // upstream issue 5
        #expect(flat("A *word* and **strong** and ~~gone~~ text.") == "A word and strong and gone text.")
        #expect(flat("Use `make verify` first.") == "Use make verify first.")
    }

    @Test func underscoresBelongToIdentifiers() {
        #expect(flat("Edit __init__.py and _private_ names.") == "Edit __init__.py and _private_ names.")
        #expect(flat("Markdown __strong__ stays too.") == "Markdown __strong__ stays too.")
    }

    /// Character normalization is not idempotent: an NBSP or CR followed by a
    /// zero-width scalar survives the selection-wide pass, so the per-block
    /// pass still matters, and a CR LF left by it is one character, not a line break.
    @Test func normalizationEdgeCasesKeepTheirOutput() {
        #expect(flat("\u{00A0}\u{200C}> quoted.") == "quoted.")
        #expect(spoken("a\r\u{200C}\n- item") == [["a item"]])
        #expect(!TextPreparer.needsNormalizing("plain ’text’ é 日本"))
        for character in ["\r", "\u{00A0}", "\u{200B}", "\u{200C}", "\u{200D}", "\u{2060}", "\u{FEFF}"] {
            #expect(TextPreparer.needsNormalizing("x" + character + "y"))
        }
    }

    @Test func shellPipelinesAreNotTables() {
        #expect(spoken("cat log | grep x | wc -l") == [["cat log | grep x | wc -l"]])
        #expect(spoken("Run a | b now.\nThen stop.") == [["Run a | b now.", "Then stop."]])
    }

    @Test func headerlessPipeTableNeedsASeparatorRow() {
        #expect(spoken("Name | Age\n--- | ---\nAnn | 30") == [["Name, Age"], ["Ann, 30"]])
    }

    @Test func headingAndLinkNegatives() {
        #expect(flat("issue #42 and C# code") == "issue #42 and C# code")
        #expect(flat("#hashtag stays") == "#hashtag stays")
        #expect(flat("an [aside] in brackets stays") == "an [aside] in brackets stays")
        #expect(flat("three backticks ``` inside a line stay") == "three backticks ``` inside a line stay")
    }

    @Test func promptInsideACodeFenceIsRemoved() {
        #expect(spoken("```\n$ make verify\nPASS\n```") == [["make verify"], ["PASS"]])
    }

    @Test func urlKeepsTrailingSentencePunctuation() {
        #expect(spoken("See https://example.com/a. Then go.") == [["See example.com.", "Then go."]])
        #expect(flat("Visit https://example.com/x, then rest.") == "Visit example.com, then rest.")
    }

    @Test func operatorsAndIdentifiersStay() {
        #expect(flat("a * b = c") == "a * b = c")
        #expect(flat("x -> y and a > b") == "x -> y and a > b")
        #expect(flat("call snake_case_name now") == "call snake_case_name now")
        #expect(flat("a && b || c") == "a && b || c")
    }

    @Test func headingsQuotesAndBulletsAreRemoved() {
        #expect(spoken("# Title\nBody text.") == [["Title"], ["Body text."]])
        #expect(flat("> quoted line") == "quoted line")
        #expect(spoken("Intro.\n- first item\n- second item\n1. numbered") == [["Intro."], ["first item"], ["second item"], ["numbered"]])
        #expect(flat("5 - 3 is two") == "5 - 3 is two")
    }

    @Test func promptAtLineStartOnly() {
        #expect(flat("$ ls -la") == "ls -la")
        #expect(flat("It costs $5 today") == "It costs $5 today")
        #expect(flat("% make test") == "make test")
        #expect(flat("100 % sure") == "100 % sure")
    }

    @Test func urlsBecomeHostNames() {
        #expect(flat("See https://www.example.com/a/b?c=1 now.") == "See example.com now.")
        #expect(flat("Read [the docs](https://example.com/x) today.") == "Read the docs today.")
        #expect(flat("example.com stays as written") == "example.com stays as written")
    }

    @Test func terminalNoiseIsRemoved() {
        #expect(flat("\u{1B}[31mred\u{1B}[0m text") == "red text")
        #expect(flat("│ cell │ ─────") == "cell")
        #expect(flat("before\n========\nafter") == "before after")
        #expect(flat("a-b and x--y stay") == "a-b and x--y stay")
    }

    @Test func pathsAndHashesStayAsWritten() {
        #expect(flat("Open /usr/local/bin/swift and commit a3f9c2e1.") == "Open /usr/local/bin/swift and commit a3f9c2e1.")
    }

    @Test func hyphenRejoinOnlyForOCR() {
        #expect(flat("infor-\nmation", source: .ocr) == "information")
        #expect(flat("well-\nknown") == "well- known")
        #expect(flat("Paris-\nLondon", source: .ocr) == "Paris- London")
    }

    @Test func tableRowsReadInRowOrder() {
        // Upstream issue 1: a Markdown table is read row by row.
        let table = "| Name | Age |\n|---|---|\n| Ann | 30 |\n| Bob | 41 |"
        #expect(spoken(table) == [["Name, Age"], ["Ann, 30"], ["Bob, 41"]])
    }

    @Test func codeFencesDropAndCodeLinesStay() {
        let text = "Run this:\n```\nlet x = a * b\n```\nDone."
        #expect(spoken(text) == [["Run this:"], ["let x = a * b"], ["Done."]])
    }

    @Test func normalizesLineEndingsSpacesAndZeroWidth() {
        #expect(flat("one\r\ntwo\u{00A0}three\u{200B}four") == "one two threefour")
    }

    @Test func blockBoundariesAreParagraphs() {
        #expect(spoken("First one. Second one.\n\nThird.") == [["First one.", "Second one."], ["Third."]])
    }

    @Test func emptyResultMeansNothingToSay() {
        #expect(spoken("  \n ──── \n **** ").isEmpty)
    }

    @Test func ocrBlocksKeepTheirKinds() {
        let blocks: [Block] = [.tableRow(["Item", "Price"]), .listItem("- milk"), .paragraph("Total due.")]
        #expect(TextPreparer.prepare(blocks, source: .ocr).map(\.sentences) == [["Item, Price"], ["milk"], ["Total due."]])
    }

    @Test func ocrCellsDistinguishNumericComparisonsFromQuotes() {
        let rows: [Block] = [.tableRow(["Time", ">30 minutes", ">= 15", "> -2"]),
                             .tableRow(["Note", "> quoted line\n> 3 days", ">> nested quote"])]
        let text = TextPreparer.prepare(rows, source: .ocr).map { $0.sentences.joined(separator: " ") }
        #expect(Array(text) == ["Time, >30 minutes, >= 15, > -2", "Note, quoted line > 3 days, nested quote"])
        #expect(flat("> 3 days", source: .ocr) == "3 days")
        #expect(spoken("| Note | > 3 days |") == [["Note, 3 days"]])
    }

    @Test func ocrCellsKeepCurrencyAndSignedAmounts() {
        let rows: [Block] = [.tableRow(["Price", "$ 30", "- 5", "+ 10"]), .tableRow(["Note", "- cash", "$ echo total"])]
        let text = TextPreparer.prepare(rows, source: .ocr).map { $0.sentences.joined(separator: " ") }
        #expect(Array(text) == ["Price, $ 30, - 5, + 10", "Note, cash, echo total"])
        #expect(flat("- 5", source: .ocr) == "5")
        #expect(spoken("| List | - 5 |") == [["List, 5"]])
    }

    @Test func ocrCellsDistinguishCurrencyCodesFromOrdinaryWords() {
        let rows: [Block] = [.tableRow(["Price", "- EUR 12.50", "+ CA$20", "> CHF 9"]),
                             .tableRow(["Note", "- PAY 30 at the desk", "> USD only", "$ echo 30"])]
        let text = TextPreparer.prepare(rows, source: .ocr).map { $0.sentences.joined(separator: " ") }
        #expect(Array(text) == ["Price, - EUR 12.50, + CA$20, > CHF 9", "Note, PAY 30 at the desk, USD only, echo 30"])
        #expect(flat("- USD 30", source: .ocr) == "USD 30")
        #expect(spoken("| Note | > CHF 9 |") == [["Note, CHF 9"]])
    }
}

/// The pre-optimization composition, deliberately independent of both iterator entry points.
private func referenceUnits(_ content: ReadingContent) -> AnyIterator<SynthesisUnit> {
    let (blocks, source): (AnySequence<Block>, TextSource) = switch content {
    case let .text(text): (AnySequence(TextPreparer.blocks(fromSelection: text)), .selection)
    case let .document(blocks): (AnySequence(blocks), .ocr)
    }
    return AnyIterator(UnitChunker(TextPreparer.prepare(blocks, source: source)).makeIterator())
}

private func checkStream(_ content: ReadingContent) throws {
    let reference = referenceUnits(content)
    let actual = TextPreparer.units(for: content)
    var count = 0
    while let expected = reference.next() {
        let unit = try #require(actual.next())
        try #require(unit == expected && unit.text.utf8.elementsEqual(expected.text.utf8))
        count += 1
    }
    #expect(actual.next() == nil)
    #expect(TextPreparer.hasSpeakableText(content) == (count > 0))
}

@Suite(.serialized) struct PlainTextPreparationBenchmark {
    private enum Mode { case first, twice, all }

    private func fixture(_ name: String) throws -> String {
        var root = URL(fileURLWithPath: #filePath)
        for _ in 0..<5 { root.deleteLastPathComponent() }
        return try String(contentsOf: root.appendingPathComponent("Fixtures/\(name).txt"), encoding: .utf8)
    }

    private func elapsed(_ action: () -> Int) -> Double {
        let start = DispatchTime.now().uptimeNanoseconds
        var bytes = 0
        for _ in 0..<5 { bytes += action() }
        let nanos = DispatchTime.now().uptimeNanoseconds - start
        precondition(bytes > 0)
        return Double(nanos) / 5_000_000
    }

    private func compare(_ label: String, _ text: String, modes: [Mode] = [.first], minimum: Double? = nil) throws {
        let content = ReadingContent.text(text)
        try checkStream(content)
        guard ProcessInfo.processInfo.environment["CAPTALO_PREPARATION_BENCHMARK"] == "1" else { return }
        for mode in modes {
            func run(candidate: Bool) -> Int {
                if mode == .twice {
                    guard candidate ? TextPreparer.hasSpeakableText(content) : referenceUnits(content).next() != nil
                    else { return 0 }
                }
                let units = candidate ? TextPreparer.units(for: content) : referenceUnits(content)
                if mode == .all { return IteratorSequence(units).reduce(0) { $0 + $1.text.utf8.count } }
                return units.next()?.text.utf8.count ?? 0
            }
            var baseline = [Double](), candidate = [Double](), ratios = [Double]()
            for pair in 0...31 {
                let candidateFirst = pair.isMultiple(of: 2)
                let first = elapsed { run(candidate: candidateFirst) }
                let second = elapsed { run(candidate: !candidateFirst) }
                if pair == 0 { continue }
                let (old, new) = candidateFirst ? (second, first) : (first, second)
                baseline.append(old)
                candidate.append(new)
                ratios.append(old / new)
            }
            let old = baseline.sorted()[15], new = candidate.sorted()[15], speedup = ratios.sorted()[15]
            print("paired", label, mode, old, new, speedup)
            if let minimum {
                if mode == .first { #expect(speedup >= minimum) }
                else { #expect(speedup > 1) }
            } else if mode == .first {
                #expect(new <= old + max(old * 0.1, 0.05))
            }
        }
    }

    @Test func longFixture() throws {
        let text = try fixture("speech-long-unpunctuated")
        try #require(text.utf8.count == 20_002 && text.hasSuffix("\n"))
        try compare("fixture", text, modes: [.first, .twice, .all], minimum: 10)
    }

    @Test func scaleAndControls() throws {
        let phrase = "This is a simple sentence about the weather. "
        let large = String(repeating: phrase, count: 15_000)
        try compare("large", large, minimum: 10)
        try compare("short", String(repeating: phrase, count: 3), modes: [.first, .twice, .all])
        try compare("markup", fixture("speech-completeness"), modes: [.first, .twice, .all])
        try compare("capture", fixture("capture-matrix"))
        try compare("unicode", String(repeating: "El día comenzó con una lluvia fría. ", count: 15_000))
        try compare("late", large + "\t")
        try compare("list", String(repeating: "- " + phrase + "\n", count: 15_000))
    }
}

@Suite struct PlainTextPreparationTests {
    @Test func eligibility() {
        let line = "Abc 12! \"Hi\" (it's me), yes. Really? A; B"
        for suffix in ["", " ", "\n", " \n"] {
            #expect(TextPreparer.plainParagraph(line + suffix) == line)
        }
        for input in ["", " a", "1. Item", "a  b", "a\n\n", "a\r\n", "a\nb", "a-b", "a:b", "aé",
                      String(repeating: "a", count: 675_000) + "\t"] {
            #expect(TextPreparer.plainParagraph(input) == nil)
        }
    }

    @Test func numberedListKeepsOnlyItem() {
        let units = TextPreparer.units(for: .text("1. Item"))
        #expect(units.next()?.text == "Item")
        #expect(units.next() == nil)
    }

    @Test func silentThenPlain() {
        let noise = ReadingContent.text("  \n ──── \n **** ")
        #expect(!TextPreparer.hasSpeakableText(noise))
        #expect(TextPreparer.units(for: noise).next() == nil)
        let plain = ReadingContent.text("Hello world. \n")
        #expect(TextPreparer.hasSpeakableText(plain))
        let units = TextPreparer.units(for: plain)
        #expect(units.next() == SynthesisUnit(id: 0, paragraphID: 0, sentenceID: 0,
                                              text: "Hello world.", endsSentence: true, endsParagraph: true))
        #expect(units.next() == nil)
    }

    @Test func equivalentStreams() throws {
        let cases = [
            "", " ", "1. Item", "2) Task", "a  b", "A. B. ", "# title", "**word**", "http://test.com",
            "café", "a\r\nb", "a\u{200B}b", "a | b\n---|---", "Alice didn't see the cat! Is it here?",
            String(repeating: "One small step. ", count: 160), String(repeating: "a", count: 1_250),
            "a\n\n", "a\tb", " leading", "\u{00A0}\u{200C}> quoted.", "a\r\u{200C}\n- item",
            "Cafe\u{301} 👩‍💻", "\u{1B}[31mred\u{1B}[0m", "Read [this](https://example.com/a).",
            "Run:\n```\n$ echo word\n```", "────", "This is the Test voice. Select text and press your shortcut to hear it."
        ]
        for text in cases { try checkStream(.text(text)) }
        for value in 0...127 {
            let c = String(UnicodeScalar(value)!)
            for text in [c + " word", "A" + c + "B", "A" + c + c + "B", "A" + c, "1" + c + " word"] {
                try checkStream(.text(text))
            }
        }
        for length in [159, 160, 161, 399, 400, 401] {
            let token = String(repeating: "a", count: length)
            try checkStream(.text(length < 200 ? token : "Short. " + token))
        }
        try checkStream(.document([.paragraph("infor-\nmation"), .tableRow(["Item", "Price"])]))
        try checkStream(.document([.paragraph("  ")]))
    }
}
