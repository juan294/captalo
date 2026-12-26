import CaptaloCore
import CaptaloOCR
import Foundation

/// Look for whole marker words, including any not expected on this page.
private let markers = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India", "Juliet", "Kilo", "Lima"]

// An order exception cannot hide a missing line, even one without a marker.
private let completeText = [
    "invoice": "Invoice for the harbour market Alpha billed to Marta Vidal 14 Quay Street Port Town Bravo shipped to Harbour Office 2 Pier Road Port Town Charlie item Delta price Echo rope Foxtrot 40 USD Golf paint Hotel 25 USD India total Juliet 65 USD",
    "key-value": "Alpha name Bravo Marta Vidal Charlie stall Delta number 14 Echo opened Foxtrot in 2007 Golf phone Hotel 555 0142",
]

private func words(_ text: String) -> [Substring] {
    text.lowercased().split { !$0.isLetter && !$0.isNumber }.sorted()
}

private func sequence(_ text: String) -> String {
    String(text.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).compactMap { word -> Character? in
        markers.first { word.caseInsensitiveCompare($0) == .orderedSame }?.first
    })
}

private enum Match: String {
    case exact, known, content, order, preparation

    init(blocks: String, speech: String, expected: String, known: String? = nil) {
        if speech != blocks { self = .preparation }
        else if blocks == expected { self = .exact }
        else if blocks.sorted() != expected.sorted() { self = .content }
        else if blocks == known { self = .known }
        else { self = .order }
    }
}

/// Check the comparator independently of Vision, including its exception path.
private func checkControls() {
    func match(_ text: String) -> Match {
        let letters = sequence(text)
        return Match(blocks: letters, speech: letters, expected: "AB")
    }
    guard words("Port Town Port Town") != words("Port Town"),
          words("14 Street") != words("Street"), words("2 Pier") == words("Pier, 2."),
          match("Alphabet Alpha. BRAVO!") == .exact,
          match("Alpha") == .content, match("Alpha Alpha Bravo") == .content,
          match("Bravo Alpha") == .order, match("Alpha Bravo Lima") == .content,
          Match(blocks: "AB", speech: "BA", expected: "AB") == .preparation,
          Match(blocks: "A", speech: "A", expected: "AB", known: "A") == .content,
          Match(blocks: "ACB", speech: "ACB", expected: "ABC", known: "BAC") == .order
    else { fail("layout marker controls failed") }
}

func checkLayouts(in directory: URL) async throws {
    checkControls()
    let data = try Data(contentsOf: directory.appendingPathComponent("order.json"))
    let order = try JSONDecoder().decode([String: String].self, from: data)
    guard order.count == 12 else { fail("expected 12 layout definitions") }

    // Only the two column-first permutations observed on both macOS 27 sets.
    let known = ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 27
        ? ["invoice": "ACEGIBDFHJ", "key-value": "ACEGBDFH"] : [:]
    var failures = 0
    for suffix in ["", "-variant"] {
        var exact = 0
        for (page, expected) in order.sorted(by: { $0.key < $1.key }) {
            let name = page + suffix
            let image = try load(directory.appendingPathComponent(name + ".png").path)
            let start = ContinuousClock.now
            let items: [TranscriptItem]
            do {
                items = try await VisionRecognizer().recognize(image)
            } catch {
                failures += 1
                print("recognition failed \(name) after \(start.duration(to: .now)): \(error)")
                continue
            }
            let recognized = ContinuousClock.now
            let blocks = DocumentTranscript.blocks(items)
            let ordered = ContinuousClock.now
            let text = ReadingContent.document(blocks).plainText
            let prepared = TextPreparer.units(for: .document(blocks)).map(\.text).joined(separator: " ")
            let transcript = sequence(text)
            let speech = sequence(prepared)
            let result: Match
            if let source = completeText[page], words(text) != words(source) || words(prepared) != words(source) {
                result = .content
            } else {
                result = Match(blocks: transcript, speech: speech, expected: expected, known: known[page])
            }
            switch result {
            case .exact: exact += 1
            case .known: break
            case .content, .order, .preparation: failures += 1
            }
            let recognitionMs = start.duration(to: recognized) / .milliseconds(1)
            let orderingMs = recognized.duration(to: ordered) / .milliseconds(1)
            print("\(result.rawValue) \(name) want=\(expected) blocks=\(transcript) speech=\(speech) visionMs=\(recognitionMs) orderMs=\(orderingMs)")
        }
        print("Exact layouts (\(suffix.isEmpty ? "reference" : "variant")): \(exact)/\(order.count)")
    }
    if failures > 0 { fail("\(failures) layout mismatches") }
}
