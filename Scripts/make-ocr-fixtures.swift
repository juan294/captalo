// Renders the synthetic OCR fixtures from text written for this project
// (plan phase 5): Fixtures/ocr-two-column.png, ocr-table.png, ocr-terms.png,
// ocr-open-table.png and ocr-questions.png, plus the paired pages in ocr-layouts/.
// Usage: xcrun swift Scripts/make-ocr-fixtures.swift <output directory>
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Fixtures")

func canvas(_ width: Int, _ height: Int) -> CGContext {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    return context
}

func attributed(_ text: String, size: CGFloat, bold: Bool = false, family: String = "Helvetica") -> NSAttributedString {
    let font = CTFontCreateWithName((bold ? family + "-Bold" : family) as CFString, size, nil)
    return NSAttributedString(string: text, attributes: [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1),
    ])
}

/// Draws wrapped text in `rect` (top-left y measured from the top of the image).
@discardableResult
func draw(_ text: String, in rect: CGRect, size: CGFloat, bold: Bool = false, context: CGContext, imageHeight: Int, family: String = "Helvetica") -> CTFrame {
    let frameRect = CGRect(x: rect.minX, y: CGFloat(imageHeight) - rect.maxY, width: rect.width, height: rect.height)
    let setter = CTFramesetterCreateWithAttributedString(attributed(text, size: size, bold: bold, family: family))
    let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: frameRect, transform: nil), nil)
    CTFrameDraw(frame, context)
    return frame
}

func save(_ context: CGContext, _ name: String) {
    let url = output.appendingPathComponent(name)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, context.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print(url.path)
}

// Two columns under a full-width title. The left column must be read first.
do {
    let width = 1700, height = 1100
    let context = canvas(width, height)
    draw("Notes from the harbour market", in: CGRect(x: 80, y: 60, width: 1540, height: 70), size: 44, bold: true,
         context: context, imageHeight: height)
    let left = [
        "Alpha. The market opens at six, an hour before the first ferry leaves the quay and the bakers arrive with their carts.",
        "Bravo. Marta has run the vegetable stall for nineteen years and keeps a small notebook in her apron pocket.",
        "Charlie. By noon the square is crowded, and the fishmonger tells the same joke to everyone who will listen.",
    ]
    let right = [
        "Delta. Behind the market two friends repair old radios on a bench covered with valves, screws and wire.",
        "Echo. The last ferry leaves at six in the evening, and the captain still enjoys the slow turn into the harbour.",
    ]
    for (index, text) in left.enumerated() {
        draw(text, in: CGRect(x: 80, y: 190 + index * 280, width: 700, height: 240), size: 30, context: context, imageHeight: height)
    }
    for (index, text) in right.enumerated() {
        draw(text, in: CGRect(x: 920, y: 190 + index * 280, width: 700, height: 240), size: 30, context: context, imageHeight: height)
    }
    save(context, "ocr-two-column.png")
}

// A ruled table under a heading, then a closing paragraph.
do {
    let width = 1400, height = 900
    let context = canvas(width, height)
    draw("Ferry timetable", in: CGRect(x: 80, y: 50, width: 1240, height: 70), size: 44, bold: true, context: context, imageHeight: height)
    let rows = [["Route", "Departure", "Price"], ["Island", "07:10", "6.50"], ["Lighthouse", "09:40", "4.25"], ["Old town", "12:15", "3.00"]]
    let left = 80, top = 170, columnWidth = 400, rowHeight = 110
    context.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    context.setLineWidth(3)
    for row in 0...rows.count {
        let y = height - (top + row * rowHeight)
        context.move(to: CGPoint(x: left, y: y))
        context.addLine(to: CGPoint(x: left + columnWidth * 3, y: y))
    }
    for column in 0...3 {
        let x = left + column * columnWidth
        context.move(to: CGPoint(x: x, y: height - top))
        context.addLine(to: CGPoint(x: x, y: height - (top + rows.count * rowHeight)))
    }
    context.strokePath()
    for (rowIndex, row) in rows.enumerated() {
        for (columnIndex, cell) in row.enumerated() {
            draw(cell, in: CGRect(x: left + columnIndex * columnWidth + 24, y: top + rowIndex * rowHeight + 30, width: columnWidth - 40, height: 60),
                 size: 34, bold: rowIndex == 0, context: context, imageHeight: height)
        }
    }
    draw("Tickets are sold at the office beside the quay.", in: CGRect(x: 80, y: 700, width: 1240, height: 80), size: 30,
         context: context, imageHeight: height)
    save(context, "ocr-table.png")
}

// Terms beside definitions, without rules. Each term is read with its definition.
do {
    let width = 1500, height = 700
    let context = canvas(width, height)
    let terms = [
        ("Quay", "The stone edge where the ferry ties up and the carts wait for the crates."),
        ("Valve", "A glass part of an old radio. It glows when the set is warm."),
        ("Stall", "A table with a roof, rented by the week from the town."),
    ]
    for (index, term) in terms.enumerated() {
        draw(term.0, in: CGRect(x: 80, y: 80 + index * 180, width: 260, height: 60), size: 30, bold: true, context: context, imageHeight: height)
        draw(term.1, in: CGRect(x: 400, y: 80 + index * 180, width: 1000, height: 150), size: 30, context: context, imageHeight: height)
    }
    save(context, "ocr-terms.png")
}

// A table with sentences in its cells and no rules. It is read row by row.
do {
    let width = 1500, height = 800
    let context = canvas(width, height)
    let rows = [
        ["Ferry", "Times", "Payment"],
        ["North", "Alpha. Boats leave at six and return at noon with the catch.", "Delta. Bring cash, because the kiosk takes no cards at all."],
        ["South", "Bravo. Boats leave at nine and carry only passengers and post.", "Echo. Buy the ticket online and show the code at the gate."],
    ]
    for (row, cells) in rows.enumerated() {
        for (column, text) in cells.enumerated() {
            draw(text, in: CGRect(x: [100, 420, 920][column], y: row == 0 ? 105 : 200 + (row - 1) * 220, width: 450, height: 190),
                 size: row == 0 ? 32 : 28, bold: row == 0, context: context, imageHeight: height)
        }
    }
    save(context, "ocr-open-table.png")
}

// A ruled table of questions and answers without a header. Each question is read with its answer.
do {
    let width = 1500, height = 800
    let context = canvas(width, height)
    let rows = [
        ["Can I bring a bicycle on the ferry in the summer?", "Yes, if there is room on deck after the cars."],
        ["Where do I buy a ticket when the kiosk is closed?", "Pay the crew on board, in cash or by card."],
        ["How long does the crossing to the island usually take?", "About forty minutes, or an hour when the sea is rough."],
    ]
    context.setStrokeColor(CGColor(red: 0, green: 0, blue: 0, alpha: 1))
    context.setLineWidth(3)
    for y in [80, 280, 480, 680] {
        context.move(to: CGPoint(x: 80, y: height - y))
        context.addLine(to: CGPoint(x: 1400, y: height - y))
    }
    for x in [80, 740, 1400] {
        context.move(to: CGPoint(x: x, y: height - 80))
        context.addLine(to: CGPoint(x: x, y: height - 680))
    }
    context.strokePath()
    for (row, cells) in rows.enumerated() {
        for (column, text) in cells.enumerated() {
            draw(text, in: CGRect(x: 110 + column * 660, y: 120 + row * 200, width: 560, height: 140), size: 30, context: context, imageHeight: height)
        }
    }
    save(context, "ocr-questions.png")
}

// Marker words are unique per page. The intended order is in Fixtures/ocr-layouts/order.json.
struct Label {
    let text: String
    let x, y, width, size: CGFloat
    let bold: Bool

    init(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, size: CGFloat = 26, bold: Bool = false) {
        self.text = text
        self.x = x
        self.y = y
        self.width = width
        self.size = size
        self.bold = bold
    }
}

let names = ["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel", "India", "Juliet", "Kilo", "Lima"]
let prose = [
    "The market opens at six, an hour before the first ferry leaves the quay and the bakers arrive with their carts.",
    "Marta has run the vegetable stall for nineteen years and keeps a small notebook in her apron pocket every day.",
    "By noon the square is crowded, and the fishmonger tells the same joke to everyone who will stop and listen.",
    "Two friends repair old radios on a bench covered with valves, screws and wire behind the busy market hall.",
    "The last ferry leaves at six in the evening, and the captain still enjoys the slow turn into the harbour.",
    "Rain is common in spring, so the stalls keep canvas covers folded under the counters until they are needed.",
]

func paragraph(_ i: Int) -> String { "\(names[i]). \(prose[i % prose.count])" }

func title(_ text: String = "Notes from the harbour market") -> Label {
    Label(text, 80, 50, 1540, size: 44, bold: true)
}

func columns(from: Int = 0, top: CGFloat, rows: Int, step: CGFloat, width: CGFloat, stride: CGFloat, count: Int) -> [Label] {
    (0..<count).map { i in
        Label(paragraph(from + i), 80 + CGFloat(i / rows) * stride, top + CGFloat(i % rows) * step, width)
    }
}

func table(_ y: CGFloat, from: Int) -> [Label] {
    (0..<3).flatMap { row -> [Label] in
        let i = from + row * 2
        let top = y + CGFloat(row) * 110
        let detail = row == 0 ? "timetable" : "boats leave at six and return at noon with the mail on board"
        return [Label("\(names[i]) route", 80, top, 260), Label("\(names[i + 1]) \(detail)", 400, top, 560)]
    }
}

func layout(_ name: String, _ labels: [Label]) {
    for variant in [false, true] {
        let context = canvas(1700, 1100)
        var occupied: [CGRect] = []
        for label in labels {
            let x = label.x + (variant ? (label.x < 850 ? -8 : 8) : 0)
            let y = label.y * (variant ? 0.98 : 1)
            let rect = CGRect(x: x, y: y, width: label.width, height: 400)
            let frame = draw(label.text, in: rect, size: label.size - (variant ? 1 : 0), bold: label.bold,
                             context: context, imageHeight: 1100, family: variant ? "HelveticaNeue" : "Helvetica")
            precondition(CTFrameGetVisibleStringRange(frame).length == label.text.utf16.count, "\(name) clipped text")
            let lines = CTFrameGetLines(frame) as! [CTLine]
            var box = CGRect.null
            var origins = [CGPoint](repeating: .zero, count: lines.count)
            CTFrameGetLineOrigins(frame, CFRange(), &origins)
            for (line, origin) in zip(lines, origins) {
                var ascent: CGFloat = 0, descent: CGFloat = 0
                let length = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
                let bounds = CGRect(x: x + origin.x, y: y + rect.height - origin.y - ascent, width: length, height: ascent + descent)
                precondition(CGRect(x: 0, y: 0, width: 1700, height: 1100).contains(bounds), "\(name) outside page")
                box = box.union(bounds)
            }
            precondition(!occupied.contains(where: { $0.intersects(box) }), "\(name) overlapping labels \(box)")
            occupied.append(box)
        }
        let suffix = variant ? "-variant" : ""
        save(context, "ocr-layouts/\(name)\(suffix).png")
    }
}

try FileManager.default.createDirectory(at: output.appendingPathComponent("ocr-layouts"), withIntermediateDirectories: true)
layout("three-columns", [title()] + columns(top: 180, rows: 2, step: 260, width: 460, stride: 530, count: 6))
layout("banded-columns", [title()] + columns(top: 160, rows: 2, step: 170, width: 700, stride: 800, count: 4)
    + [Label("Echo section about the evening crossing and the people who wait for it on the long stone quay by the harbour", 80, 540, 1540, size: 30, bold: true)]
    + columns(from: 5, top: 640, rows: 2, step: 170, width: 700, stride: 800, count: 4))
layout("short-mid-heading", columns(top: 80, rows: 2, step: 170, width: 700, stride: 800, count: 4)
    + [Label("Echo evening crossing", 640, 480, 420, size: 34, bold: true)]
    + columns(from: 5, top: 580, rows: 2, step: 170, width: 700, stride: 800, count: 4))
layout("narrow-gutter", columns(top: 80, rows: 3, step: 200, width: 765, stride: 790, count: 6))
layout("sidebar", ["Alpha overview", "Bravo tickets", "Charlie maps", "Delta contact"].enumerated().map {
    Label($1, 60, 90 + CGFloat($0) * 80, 300)
} + (4..<8).map { Label(paragraph($0), 460, 80 + CGFloat($0 - 4) * 170, 1100) })
layout("two-lists", ["Alpha fruit", "Bravo apples", "Charlie pears", "Delta plums"].enumerated().map {
    Label($1, 80, 90 + CGFloat($0) * 70, 500, bold: $0 == 0)
} + ["Echo tools", "Foxtrot hammer", "Golf wrench", "Hotel pliers"].enumerated().map {
    Label($1, 900, 90 + CGFloat($0) * 70, 500, bold: $0 == 0)
})
layout("key-value", [("Alpha name", "Bravo Marta Vidal"), ("Charlie stall", "Delta number 14"),
                     ("Echo opened", "Foxtrot in 2007"), ("Golf phone", "Hotel 555 0142")].enumerated().flatMap {
    [Label($1.0, 80, 90 + CGFloat($0) * 70, 400), Label($1.1, 520, 90 + CGFloat($0) * 70, 600)]
})
layout("two-tables", table(80, from: 0)
    + [Label("The winter timetable is shorter and depends on the weather, so please check the notice board before you travel to the island.", 80, 440, 1540)]
    + table(580, from: 6))
layout("table-beside-prose", table(80, from: 0) + (6..<9).map { Label(paragraph($0), 1080, 80 + CGFloat($0 - 6) * 260, 540) })
layout("invoice", [title("Invoice for the harbour market"),
                   Label("Alpha billed to\nMarta Vidal\n14 Quay Street\nPort Town", 80, 160, 500),
                   Label("Bravo shipped to\nHarbour Office\n2 Pier Road\nPort Town", 950, 160, 500)]
    + ["Charlie item", "Delta price", "Echo rope", "Foxtrot 40 USD", "Golf paint", "Hotel 25 USD", "India total", "Juliet 65 USD"]
        .enumerated().map { Label($1, 80 + CGFloat($0 % 2) * 870, 440 + CGFloat($0 / 2) * 70, 500) })
layout("faq-rows", (0..<3).flatMap { row -> [Label] in
    let top = 80 + CGFloat(row) * 260
    return [Label("\(names[row * 2]) question. Where can I buy a ticket for the ferry when the kiosk by the quay is closed for the day?", 80, top, 640, bold: true),
            Label("\(names[row * 2 + 1]) answer. \(prose[row]) Pay the crew in cash.", 860, top, 700)]
})
layout("header-footer", [Label("Alpha gazette", 80, 30, 300, size: 20), Label("Bravo page 7", 1450, 30, 200, size: 20)]
    + columns(from: 2, top: 120, rows: 3, step: 200, width: 700, stride: 800, count: 5)
    + [Label("Hotel printed in Port Town", 700, 1030, 400, size: 20)])
