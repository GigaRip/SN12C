// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// Legends and grid position for one key on the 4 × 10 keyboard.
///
/// Legend strings use a little markup: `{x}` is an italic serif variable,
/// `|I|` an upright serif letter, `[n]` a subscript,
/// `‹x›` an italic serif variable as tall as the capitals beside it,
/// `«x»` a heavier, sturdier italic variable for a key face,
/// a thin space (U+2009) or hair space (U+200A) a small fixed gap,
/// and `<x>` a heavy italic superscript for a key face.
struct KeySpec: Identifiable {
    let key: Key
    let label: String
    let fLabel: String?
    let gLabel: String?
    let row: Int
    let col: Int

    var id: Key { key }

    init(_ key: Key, _ label: String, f: String? = nil, g: String? = nil, row: Int, col: Int) {
        self.key = key
        self.label = label
        self.fLabel = f
        self.gLabel = g
        self.row = row
        self.col = col
    }
}

/// A gold bracket grouping several f-shifted legends: BOND, DEPRECIATION and CLEAR.
struct KeyGroup: Identifiable {
    let title: String
    let row: Int
    let firstCol: Int
    let lastCol: Int
    /// True when the keys below also carry their own gold legends under the bracket.
    let hasLabelsBelow: Bool

    var id: String { title }
}

enum KeyLayout {
    static let keys: [KeySpec] = [
        KeySpec(.n, "n", f: "AMORT", g: "12×", row: 0, col: 0),
        KeySpec(.i, "i", f: "INT", g: "12÷", row: 0, col: 1),
        KeySpec(.pv, "PV", f: "NPV", g: "CFo", row: 0, col: 2),
        KeySpec(.pmt, "PMT", f: "RND", g: "CFj", row: 0, col: 3),
        KeySpec(.fv, "FV", f: "IRR", g: "Nj", row: 0, col: 4),
        KeySpec(.chs, "CHS", g: "DATE", row: 0, col: 5),
        KeySpec(.d7, "7", g: "BEG", row: 0, col: 6),
        KeySpec(.d8, "8", g: "END", row: 0, col: 7),
        KeySpec(.d9, "9", g: "MEM", row: 0, col: 8),
        KeySpec(.divide, "÷", row: 0, col: 9),

        KeySpec(.yx, "«y»<x>", f: "PRICE", g: "√{x}", row: 1, col: 0),
        KeySpec(.inv, "1/«x»", f: "YTM", g: "{e}<x>", row: 1, col: 1),
        KeySpec(.percentT, "%T", f: "SL", g: "LN", row: 1, col: 2),
        KeySpec(.deltaPercent, "Δ%", f: "SOYD", g: "FRAC", row: 1, col: 3),
        KeySpec(.percent, "%", f: "DB", g: "INTG", row: 1, col: 4),
        KeySpec(.eex, "EEX", g: "ΔDYS", row: 1, col: 5),
        KeySpec(.d4, "4", g: "D.MY", row: 1, col: 6),
        KeySpec(.d5, "5", g: "M.DY", row: 1, col: 7),
        KeySpec(.d6, "6", g: "{x̄}\u{2009}w", row: 1, col: 8),
        KeySpec(.multiply, "×", row: 1, col: 9),

        KeySpec(.rs, "R/S", f: "P/R", g: "PSE", row: 2, col: 0),
        KeySpec(.sst, "SST", f: "Σ", g: "BST", row: 2, col: 1),
        KeySpec(.rollDown, "R↓", f: "PRGM", g: "GTO", row: 2, col: 2),
        KeySpec(.swap, "«x»≷«y»", f: "FIN", g: "‹x›≤‹y›", row: 2, col: 3),
        KeySpec(.clx, "CL\u{200A}‹x›", f: "REG", g: "‹x›=0", row: 2, col: 4),
        KeySpec(.enter, "ENTER", f: "PREFIX", g: "LST\u{200A}‹x›", row: 2, col: 5),
        KeySpec(.d1, "1", g: "{x̂}\u{2009},\u{2009}{r}", row: 2, col: 6),
        KeySpec(.d2, "2", g: "{ŷ}\u{2009},\u{2009}{r}", row: 2, col: 7),
        KeySpec(.d3, "3", g: "~n!~", row: 2, col: 8),
        KeySpec(.subtract, "−", row: 2, col: 9),

        KeySpec(.on, "ON", row: 3, col: 0),
        KeySpec(.shiftF, "f", row: 3, col: 1),
        KeySpec(.shiftG, "g", row: 3, col: 2),
        KeySpec(.sto, "STO", row: 3, col: 3),
        KeySpec(.rcl, "RCL", row: 3, col: 4),
        KeySpec(.d0, "0", g: "{x̄}", row: 3, col: 6),
        KeySpec(.dot, "•", g: "s", row: 3, col: 7),
        KeySpec(.sigmaPlus, "Σ+", g: "Σ−", row: 3, col: 8),
        KeySpec(.add, "+", row: 3, col: 9),
    ]

    static let groups: [KeyGroup] = [
        KeyGroup(title: "BOND", row: 1, firstCol: 0, lastCol: 1, hasLabelsBelow: true),
        KeyGroup(title: "DEPRECIATION", row: 1, firstCol: 2, lastCol: 4, hasLabelsBelow: true),
        KeyGroup(title: "CLEAR", row: 2, firstCol: 1, lastCol: 5, hasLabelsBelow: true),
    ]
}
