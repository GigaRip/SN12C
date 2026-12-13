// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import SwiftUI

/// The underside of the calculator: the quick-reference label on the real machine's back,
/// on the moulded case. It has worked examples for dates, simple interest, amortization,
/// bonds and depreciation, each with the keys to press, and where the statistics are kept.
struct BackView: View {
    /// The size the label is laid out at. It is scaled to whatever size the view is given.
    static let size = CGSize(width: 802, height: 562)
    /// The label is printed in gold.
    private static let ink = Color(red: 0.89, green: 0.87, blue: 0.76)
    private static let line: CGFloat = 1.4
    private static let bold = "Helvetica-Bold"
    private static let oblique = "Helvetica-BoldOblique"
    private static let serif = "Times-Bold"

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / Self.size.width, y: size.height / Self.size.height)
            drawCase(&context, Self.size)
            drawBatteryDiagram(&context)
            drawSumsTable(&context)
            drawExamples(&context)
            drawCredit(&context)
        }
    }

    // MARK: Helpers

    private func text(
        _ context: inout GraphicsContext, _ string: String, at point: CGPoint, size: CGFloat = 11,
        anchor: UnitPoint = .center, color: Color = BackView.ink, font: String = "Helvetica-Bold"
    ) {
        context.draw(Text(string).font(.custom(font, size: size)).foregroundStyle(color), at: point, anchor: anchor)
    }

    private func stroke(_ context: inout GraphicsContext, _ path: Path, width: CGFloat = BackView.line) {
        context.stroke(path, with: .color(Self.ink), style: StrokeStyle(lineWidth: width, lineJoin: .miter))
    }

    private func lines(_ points: [CGPoint]) -> Path {
        var path = Path()
        path.addLines(points)
        return path
    }

    // MARK: Case

    /// The label's outline: one sticker, notched at the corners to clear the feet
    /// and stepped at the top left to clear the battery door.
    private static let sticker: Path = {
        let corners = [
            // Outer edges line up with the feet's outer edges; each notch clears its foot by 4 points.
            CGPoint(x: 10, y: 110), CGPoint(x: 210, y: 110), CGPoint(x: 210, y: 54), CGPoint(x: 714, y: 54),
            CGPoint(x: 714, y: 110), CGPoint(x: 792, y: 110), CGPoint(x: 792, y: 448), CGPoint(x: 714, y: 448),
            CGPoint(x: 714, y: 522), CGPoint(x: 88, y: 522), CGPoint(x: 88, y: 448), CGPoint(x: 10, y: 448),
        ]
        // Round every corner a little, as a die-cut label has.
        var path = Path()
        let count = corners.count
        for index in 0..<count {
            let corner = corners[index], next = corners[(index + 1) % count]
            if index == 0 {
                path.move(to: CGPoint(x: (corner.x + next.x) / 2, y: (corner.y + next.y) / 2))
            }
            let after = corners[(index + 2) % count]
            path.addArc(tangent1End: next, tangent2End: after, radius: 5)
        }
        path.closeSubpath()
        return path
    }()

    private func drawCase(_ context: inout GraphicsContext, _ size: CGSize) {
        let caseColor = Color(white: 0.115)
        let body = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 12)
        context.fill(body, with: .linearGradient(
            Gradient(colors: [Color(white: 0.135), caseColor, Color(white: 0.085)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
        context.stroke(body, with: .color(Color(white: 0.27)), lineWidth: 1)

        // The lip along the front edge.
        context.stroke(
            lines([CGPoint(x: 10, y: 544), CGPoint(x: size.width - 10, y: 544)]), with: .color(Color(white: 0.05)), lineWidth: 1.5)

        // Battery door: it runs up to the top edge, with three grip ridges near the top.
        var door = Path()
        door.addLines([
            CGPoint(x: 89, y: 0), CGPoint(x: 89, y: 16), CGPoint(x: 94, y: 16), CGPoint(x: 94, y: 106),
            CGPoint(x: 206, y: 106), CGPoint(x: 206, y: 0),
        ])
        context.fill(door, with: .color(Color(white: 0.145)))
        context.stroke(door, with: .color(Color(white: 0.04)), lineWidth: 1.5)
        for index in 0..<3 {
            let y = 41 + CGFloat(index) * 7
            context.stroke(
                lines([CGPoint(x: 99, y: y), CGPoint(x: 201, y: y)]), with: .color(Color(white: 0.06)), lineWidth: 2.5)
            context.stroke(
                lines([CGPoint(x: 99, y: y + 2), CGPoint(x: 201, y: y + 2)]), with: .color(Color(white: 0.22)), lineWidth: 0.7)
        }

        // Along the top the case slopes away to a thinner edge. The slope catches the
        // light, and ends in a crease that runs the full width, door included, just
        // above the grips.
        let crease: CGFloat = 33
        var slope = context
        slope.clip(to: body)
        slope.fill(
            Path(CGRect(x: 0, y: 0, width: size.width, height: crease)),
            with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.075), Color.white.opacity(0.03)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: crease)))
        context.stroke(
            lines([CGPoint(x: 1, y: crease), CGPoint(x: size.width - 1, y: crease)]), with: .color(Color(white: 0.05)), lineWidth: 1.5)
        context.stroke(
            lines([CGPoint(x: 1, y: crease + 1.5), CGPoint(x: size.width - 1, y: crease + 1.5)]),
            with: .color(Color(white: 0.2)), lineWidth: 0.7)

        // Rubber feet, one in each corner.
        for foot in [
            CGRect(x: 10, y: 58, width: 74, height: 48), CGRect(x: 718, y: 58, width: 74, height: 48),
            CGRect(x: 10, y: 452, width: 74, height: 48), CGRect(x: 718, y: 452, width: 74, height: 48),
        ] {
            let shape = Path(roundedRect: foot, cornerRadius: 4)
            context.fill(shape, with: .linearGradient(
                Gradient(colors: [Color(red: 0.20, green: 0.21, blue: 0.24), Color(red: 0.15, green: 0.16, blue: 0.18)]),
                startPoint: CGPoint(x: 0, y: foot.minY), endPoint: CGPoint(x: 0, y: foot.maxY)))
            context.stroke(shape, with: .color(Color(white: 0.05)), lineWidth: 1)
        }

        // The printed label: a matte black sticker, darker than the case it is stuck to.
        context.fill(Self.sticker, with: .color(Color(white: 0.045)))
        context.stroke(Self.sticker, with: .color(Color(white: 0.17)), lineWidth: 0.8)
    }

    // MARK: Drawing pieces

    /// One piece of a line of mixed lettering: its font and size, and how far it is
    /// dropped below the line, for subscripts, or raised above it.
    private struct Piece {
        var string: String
        var font = BackView.bold
        var size: CGFloat = 10
        var drop: CGFloat = 0

        static func plain(_ string: String, _ size: CGFloat = 10) -> Piece { Piece(string: string, size: size) }
        static func variable(_ string: String, _ size: CGFloat = 10) -> Piece {
            Piece(string: string, font: BackView.oblique, size: size)
        }
        static func serif(_ string: String, _ size: CGFloat = 12.5) -> Piece {
            Piece(string: string, font: BackView.serif, size: size)
        }
        static func low(_ string: String, _ size: CGFloat = 7) -> Piece { Piece(string: string, size: size, drop: 3) }
        static func high(_ string: String, _ size: CGFloat = 7) -> Piece { Piece(string: string, size: size, drop: -3.5) }
    }

    private func width(_ context: GraphicsContext, _ pieces: [Piece]) -> CGFloat {
        pieces.reduce(0) { total, piece in
            total + context.resolve(Text(piece.string).font(.custom(piece.font, size: piece.size)))
                .measure(in: CGSize(width: 1000, height: 100)).width
        }
    }

    /// Draws the pieces one after another along a line. `anchor` 0 starts them at the
    /// point, 0.5 centres them on it and 1 ends them there. Returns where they ended.
    @discardableResult
    private func run(
        _ context: inout GraphicsContext, _ pieces: [Piece], at point: CGPoint, anchor: CGFloat = 0
    ) -> CGFloat {
        var x = point.x - width(context, pieces) * anchor
        for piece in pieces {
            let resolved = context.resolve(
                Text(piece.string).font(.custom(piece.font, size: piece.size)).foregroundStyle(Self.ink))
            context.draw(resolved, at: CGPoint(x: x, y: point.y + piece.drop), anchor: .leading)
            x += resolved.measure(in: CGSize(width: 1000, height: 100)).width
        }
        return x
    }

    /// A line with an arrowhead at its far end.
    private func arrow(_ context: inout GraphicsContext, from start: CGPoint, to end: CGPoint, head: CGFloat = 5, width: CGFloat = 1.2) {
        let angle = atan2(end.y - start.y, end.x - start.x)
        let base = CGPoint(x: end.x - cos(angle) * head, y: end.y - sin(angle) * head)
        stroke(&context, lines([start, base]), width: width)
        var tip = Path()
        tip.move(to: end)
        tip.addLine(to: CGPoint(x: base.x - sin(angle) * head * 0.5, y: base.y + cos(angle) * head * 0.5))
        tip.addLine(to: CGPoint(x: base.x + sin(angle) * head * 0.5, y: base.y - cos(angle) * head * 0.5))
        tip.closeSubpath()
        context.fill(tip, with: .color(Self.ink))
    }

    /// A line of the label's lettering with keys and arrows in it. In the markup a key
    /// is written in square brackets, a subscript in braces, and → is drawn as an arrow.
    @discardableResult
    private func line(_ context: inout GraphicsContext, _ markup: String, at point: CGPoint, size: CGFloat = 9.2) -> CGFloat {
        var x = point.x
        var plain = ""
        func flush() {
            guard !plain.isEmpty else { return }
            x = run(&context, [.plain(plain, size)], at: CGPoint(x: x, y: point.y))
            plain = ""
        }
        var rest = Substring(markup)
        while let character = rest.first {
            rest = rest.dropFirst()
            switch character {
            case "[":
                flush()
                let end = rest.firstIndex(of: "]") ?? rest.endIndex
                let legend = [Piece.plain(String(rest[..<end]), size - 1.2)]
                rest = rest[end...].dropFirst()
                let box = CGRect(x: x + 0.8, y: point.y - size * 0.62, width: width(context, legend) + 4.6, height: size * 1.24)
                stroke(&context, Path(box), width: 0.9)
                run(&context, legend, at: CGPoint(x: box.midX, y: point.y + 0.2), anchor: 0.5)
                x = box.maxX + 1.4
            case "{":
                flush()
                let end = rest.firstIndex(of: "}") ?? rest.endIndex
                x = run(&context, [.low(String(rest[..<end]), size * 0.66)], at: CGPoint(x: x + 0.4, y: point.y))
                rest = rest[end...].dropFirst()
            case "→":
                flush()
                arrow(&context, from: CGPoint(x: x + 1, y: point.y), to: CGPoint(x: x + 13, y: point.y), head: 4.6, width: 1.2)
                x += 14
            default:
                plain.append(character)
            }
        }
        flush()
        return x
    }

    // MARK: Battery

    private func drawBatteryDiagram(_ context: inout GraphicsContext) {
        // The mark beside the cells, with its number.
        let mark = CGRect(x: 36, y: 150, width: 25, height: 25)
        stroke(&context, Path(ellipseIn: mark), width: 1.3)
        stroke(&context, Path(ellipseIn: mark.insetBy(dx: 4, dy: 4)), width: 1)
        var hook = Path()
        hook.addArc(center: CGPoint(x: mark.midX, y: mark.midY), radius: 4.5, startAngle: .degrees(200), endAngle: .degrees(20), clockwise: false)
        stroke(&context, hook, width: 1)
        text(&context, "871B", at: CGPoint(x: mark.maxX + 1, y: mark.maxY - 1), size: 7.5, anchor: .leading)

        // Three cells side by side, each with a rounded end and its terminal cap.
        for index in 0..<3 {
            let x = 104 + CGFloat(index) * 39
            let top: CGFloat = 130, bottom: CGFloat = 198
            var cell = Path()
            cell.move(to: CGPoint(x: x, y: top))
            cell.addLine(to: CGPoint(x: x + 17, y: top))
            cell.addQuadCurve(to: CGPoint(x: x + 26, y: top + 10), control: CGPoint(x: x + 26, y: top))
            cell.addLine(to: CGPoint(x: x + 26, y: bottom - 10))
            cell.addQuadCurve(to: CGPoint(x: x + 17, y: bottom), control: CGPoint(x: x + 26, y: bottom))
            cell.addLine(to: CGPoint(x: x, y: bottom))
            cell.closeSubpath()
            stroke(&context, cell, width: 1.4)
            var cap = Path()
            cap.move(to: CGPoint(x: x + 26, y: top + 10))
            cap.addQuadCurve(to: CGPoint(x: x + 31, y: top + 16), control: CGPoint(x: x + 31, y: top + 10))
            cap.addLine(to: CGPoint(x: x + 31, y: bottom - 16))
            cap.addQuadCurve(to: CGPoint(x: x + 26, y: bottom - 10), control: CGPoint(x: x + 31, y: bottom - 10))
            stroke(&context, cap, width: 1.1)
        }
        text(&context, "#1", at: CGPoint(x: 195, y: 165), size: 9.5)
    }

    // MARK: Statistics registers

    private func drawSumsTable(_ context: inout GraphicsContext) {
        let header: CGFloat = 24
        let box = CGRect(x: 122, y: 251, width: 72, height: 171)
        stroke(&context, Path(box), width: 1.6)
        stroke(&context, lines([CGPoint(x: box.minX, y: box.minY + header), CGPoint(x: box.maxX, y: box.minY + header)]))
        run(&context, [.serif("Σ", 14)], at: CGPoint(x: box.midX, y: box.minY + header / 2), anchor: 0.5)
        let size: CGFloat = 10
        let sums: [[Piece]] = [
            [.variable("n", size)], [.serif("Σ", size + 1), .variable("x", size)],
            [.serif("Σ", size + 1), .variable("x", size), .high("2", 6.5)],
            [.serif("Σ", size + 1), .variable("y", size)], [.serif("Σ", size + 1), .variable("y", size), .high("2", 6.5)],
            [.serif("Σ", size + 1), .variable("xy", size)],
        ]
        let row = (box.height - header - 8) / CGFloat(sums.count)
        for (index, sum) in sums.enumerated() {
            let y = box.minY + header + 4 + row * (CGFloat(index) + 0.5)
            run(&context, sum, at: CGPoint(x: box.minX + 30, y: y), anchor: 1)
            arrow(&context, from: CGPoint(x: box.minX + 33, y: y), to: CGPoint(x: box.minX + 48, y: y), head: 5, width: 1.3)
            run(&context, [.plain("R", size), .low(String(index + 1), 7)], at: CGPoint(x: box.minX + 51, y: y))
        }
    }

    // MARK: Worked examples

    /// One example: what is given, and the numbered steps that work it out.
    private struct Example {
        var given: [String]
        var steps: [(number: String, keys: String)]
    }

    /// The label's sections, each with its examples and the height each is given.
    private static let sections: [(name: String, examples: [(height: CGFloat, example: Example)])] = [
        ("DATE", [
            (46, Example(
                given: ["5/31/81 + 120 = ? *", "(31/5/81 + 120 = ?)†"],
                steps: [("1)", "5.311981 [ENTER] 120"), ("", "(31.051981 [ENTER] 120)"), ("2)", "[g][DATE]")])),
            (59, Example(
                given: ["6/3/83 → 10/15/84 *", "(3/6/83 → 15/10/84)†", "= ? ΔDYS"],
                steps: [
                    ("1)", "6.031983 [ENTER] 10.151984"), ("", "(3.061983 [ENTER] 15.101984)"),
                    ("2)", "[g][ΔDYS] → ΔDYS (365)"), ("(3)", "[x≷y] → ΔDYS (360)"),
                ])),
        ]),
        ("INT", [
            (72, Example(
                given: ["N = 60 DYS", "I = 7%", "PV = 450"],
                steps: [
                    ("1)", "60 [n] 7 [i] 450 [CHS][PV]"), ("2)", "[f][INT] → INT (360)"), ("(3A)", "[+] → PV + INT (360)"),
                    ("(3B)", "[R↓][x≷y] → INT (365)"), ("(3C)", "[R↓][+] → PV + INT (365)"),
                ])),
        ]),
        ("AMORT", [
            (57, Example(
                given: ["N = 30", "I = 13¾ %", "PV = 50 000", "# PMT\u{2019}S = 12"],
                steps: [
                    ("1)", "30 [g][12×] 13.75 [g][12÷] 50000 [PV]"), ("2)", "[PMT] 0 [n]"),
                    ("3)", "12 [f][AMORT] → PMT{INT}"), ("4)", "[x≷y] → PMT{PV}"),
                ])),
        ]),
        ("BOND", [
            (58, Example(
                given: ["YTM = 8¼ %", "COUPON = 6¾ %", "4/28/82 → 6/4/96 *", "(28/4/82 → 4/6/96)†"],
                steps: [
                    ("1)", "8.25 [i] 6.75 [PMT]"), ("2)", "4.281982 [ENTER] 6.041996"),
                    ("", "(28.041982 [ENTER] 4.061996)"), ("3)", "[f][PRICE]"),
                ])),
            (57, Example(
                given: ["PRICE = 88½ %", "COUPON = 6¾ %", "4/28/82 → 6/4/96 *", "(28/4/82 → 4/6/96)†"],
                steps: [
                    ("1)", "88.5 [PV] 6.75 [PMT]"), ("2)", "4.281982 [ENTER] 6.041996"),
                    ("", "(28.041982 [ENTER] 4.061996)"), ("3)", "[f][YTM]"),
                ])),
        ]),
        ("DEPR", [
            (70, Example(
                given: ["COST = 10 000", "SALV = 500", "LIFE = 5 YRS", "% DB = 125", "YR # = 1"],
                steps: [
                    ("1)", "10000 [PV] 500 [FV] 5 [n]"), ("(2A)", "1 [f][SL] → DEP{1} (SL)"), ("(2B)", "1 [f][SOYD] → DEP{1} (SOYD)"),
                    ("(2C)", "125 [i] 1 [f][DB] → DEP{1} (DB)"), ("(3)", "[x≷y] → RDV{1}"),
                ])),
        ]),
    ]

    private func drawExamples(_ context: inout GraphicsContext) {
        let left: CGFloat = 290, right: CGFloat = 650, top: CGFloat = 76
        let names = left + 21, given = names + 8, numbers = left + 160, keys = left + 190
        let pitch: CGFloat = 11.9
        var y = top
        for section in Self.sections {
            let sectionTop = y
            for (index, entry) in section.examples.enumerated() {
                if index > 0 {
                    stroke(&context, lines([CGPoint(x: names, y: y), CGPoint(x: right, y: y)]))
                }
                let count = max(entry.example.given.count, entry.example.steps.count)
                let first = y + (entry.height - pitch * CGFloat(count)) / 2 + pitch / 2 + 0.3
                for (row, string) in entry.example.given.enumerated() {
                    line(&context, string, at: CGPoint(x: given, y: first + pitch * CGFloat(row)))
                }
                for (row, step) in entry.example.steps.enumerated() {
                    let at = first + pitch * CGFloat(row)
                    // A step in brackets starts a little to the left, so the digits line up.
                    line(&context, step.number, at: CGPoint(x: step.number.hasPrefix("(") ? numbers - 6 : numbers, y: at))
                    line(&context, step.keys, at: CGPoint(x: keys, y: at))
                }
                y += entry.height
            }
            if sectionTop > top {
                stroke(&context, lines([CGPoint(x: left, y: sectionTop), CGPoint(x: right, y: sectionTop)]))
            }
            // The section's name reads up the side.
            var turned = context
            turned.translateBy(x: (left + names) / 2 + 0.3, y: (sectionTop + y) / 2)
            turned.rotate(by: .degrees(-90))
            run(&turned, [.plain(section.name, 9.2)], at: .zero, anchor: 0.5)
        }
        stroke(&context, Path(CGRect(x: left, y: top, width: right - left, height: y - top)), width: 1.6)
        stroke(&context, lines([CGPoint(x: names, y: top), CGPoint(x: names, y: y)]))

        // Which date format each mark stands for.
        line(&context, "*  [g][M.DY]", at: CGPoint(x: left + 16, y: y + 10.5), size: 8.4)
        line(&context, "†  [g][D.MY]", at: CGPoint(x: left + 88, y: y + 10.5), size: 8.4)
    }

    // MARK: Credit

    /// Where the real label has its notice of compliance, up the right-hand side.
    private func drawCredit(_ context: inout GraphicsContext) {
        let linesOfText = ["\u{201C}Built with admiration and care", "by softwarenerd using AI.\u{201D}"]
        var turned = context
        turned.translateBy(x: 684, y: 396)
        turned.rotate(by: .degrees(-90))
        for (index, string) in linesOfText.enumerated() {
            turned.draw(
                Text(string).font(.custom("Helvetica-Bold", size: 9.5)).kerning(0.6).foregroundStyle(Self.ink),
                at: CGPoint(x: index == 0 ? 0 : 5, y: CGFloat(index) * 13.5), anchor: .topLeading)
        }
    }
}
