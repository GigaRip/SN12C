// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import AVFoundation
import Foundation
import SwiftUI
import Testing
@testable import SN12C

/// The app around the engine: the table of keys the keyboard is drawn from, the Mac
/// keyboard shortcuts, the key click, and what is kept between launches.
@MainActor
@Suite struct AppTests {
    // MARK: - The table of keys the keyboard is drawn from

    @Test func everyKeyHasOneButton() {
        let drawn = KeyLayout.keys.map(\.key)
        #expect(drawn.count == Key.allCases.count)
        #expect(Set(drawn) == Set(Key.allCases))
    }

    @Test func noTwoButtonsShareAPosition() {
        var taken: [Int: Key] = [:]
        for spec in KeyLayout.keys {
            #expect((0..<4).contains(spec.row) && (0..<10).contains(spec.col), "\(spec.key) is off the keyboard")
            let cell = spec.row * 10 + spec.col
            #expect(taken[cell] == nil, "\(spec.key) is on top of \(String(describing: taken[cell]))")
            taken[cell] = spec.key
        }
        // ENTER is two rows tall, so the only gap is the place beneath it.
        let enter = KeyLayout.keys.first { $0.key == .enter }
        #expect(enter?.row == 2 && enter?.col == 5)
        let gaps = (0..<40).filter { taken[$0] == nil }
        #expect(gaps == [35])
    }

    @Test func buttonsAreWhereTheirKeycodesSay() {
        // A program line names a key by its row and column, counted from 1, with the
        // tenth column written as 0. The fixtures check those keycodes against the
        // firmware, so this ties each button's place to the real keyboard. Digit keys
        // are named by their digit, and are checked by their labels in the next test.
        // ON, f and g are never part of a program line.
        for spec in KeyLayout.keys where spec.key.digit == nil && ![.on, .shiftF, .shiftG].contains(spec.key) {
            #expect(spec.key.keycode == "\(spec.row + 1)\((spec.col + 1) % 10)", "\(spec.key) is in the wrong place")
        }
    }

    @Test func digitButtonsAreLabelledWithTheirDigits() {
        let digits = KeyLayout.keys.filter { $0.key.digit != nil }
        #expect(digits.count == 10)
        for spec in digits {
            #expect(spec.label == String(spec.key.digit!), "\(spec.key) is labelled \(spec.label)")
        }
    }

    @Test func theFiveFinancialKeysLeadTheTopRow() {
        let first = KeyLayout.keys.filter { $0.row == 0 && $0.col < 5 }.sorted { $0.col < $1.col }
        #expect(first.map(\.key) == [.n, .i, .pv, .pmt, .fv])
        #expect(first.map(\.label) == ["n", "i", "PV", "PMT", "FV"])
    }

    @Test func theGoldBracketsSitOverTheirKeys() {
        func under(_ group: KeyGroup) -> [String?] {
            KeyLayout.keys.filter { $0.row == group.row && (group.firstCol...group.lastCol).contains($0.col) }
                .sorted { $0.col < $1.col }.map(\.fLabel)
        }
        #expect(KeyLayout.groups.map(\.title) == ["BOND", "DEPRECIATION", "CLEAR"])
        #expect(under(KeyLayout.groups[0]) == ["PRICE", "YTM"])
        #expect(under(KeyLayout.groups[1]) == ["SL", "SOYD", "DB"])
        #expect(under(KeyLayout.groups[2]) == ["Σ", "PRGM", "FIN", "REG", "PREFIX"])
    }

    // MARK: - Mac keyboard shortcuts

    @Test func macKeyboardShortcutsSendTheirKeys() {
        func shortcut(_ characters: String) -> Key? {
            CalculatorView.shortcut(for: KeyEquivalent(Character(characters)), characters: characters)
        }
        // A digit is the button with that label.
        for spec in KeyLayout.keys where spec.key.digit != nil {
            #expect(shortcut(spec.label) == spec.key)
        }
        #expect(shortcut("+") == .add)
        #expect(shortcut("-") == .subtract)
        #expect(shortcut("*") == .multiply)
        #expect(shortcut("/") == .divide)
        #expect(shortcut(".") == .dot)
        #expect(CalculatorView.shortcut(for: .return, characters: "\r") == .enter)
        #expect(CalculatorView.shortcut(for: .delete, characters: "\u{7F}") == .clx)
        #expect(CalculatorView.shortcut(for: .space, characters: " ") == .rs)
        // A letter, in either case, is the key it stands for.
        let letters: [String: Key] = ["e": .eex, "n": .chs, "f": .shiftF, "g": .shiftG, "s": .sto, "r": .rcl]
        for (letter, key) in letters {
            #expect(shortcut(letter) == key)
            #expect(shortcut(letter.uppercased()) == key)
        }
        // Nothing else is a shortcut.
        for other in ["a", "b", "c", "d", "h", "x", "=", ",", "%"] {
            #expect(shortcut(other) == nil, "\(other) should not be a shortcut")
        }
    }

    @Test func shortcutsWorkTheCalculator() {
        let model = CalculatorModel(calculator: Calculator())
        for characters in ["2", "\r", "3", "+"] {
            let key = characters == "\r"
                ? CalculatorView.shortcut(for: .return, characters: characters)
                : CalculatorView.shortcut(for: KeyEquivalent(Character(characters)), characters: characters)
            model.keyDown(key!)
            model.keyUp()
        }
        #expect(model.calculator.x == DecimalFloat(5))
    }

    // MARK: - The key click

    @Test func keyClickIsAPlayableSound() throws {
        let wav = KeySound.clickWAV()
        let player = try AVAudioPlayer(data: wav)
        #expect(player.duration > 0.03 && player.duration < 0.05)
        #expect(player.numberOfChannels == 1)
    }

    // MARK: - Continuous memory

    /// Stands in for the defaults the app keeps its state in.
    private final class Shelf {
        var data: Data?
        func launch() -> CalculatorModel { CalculatorModel(saved: data, store: { self.data = $0 }) }
    }

    private static func press(_ text: String, on model: CalculatorModel) {
        for key in Machine.keys(text) {
            model.keyDown(key)
            model.keyUp()
        }
    }

    @Test func aFirstLaunchIsAFreshCalculator() {
        let shelf = Shelf()
        #expect(shelf.launch().calculator == Calculator())
    }

    @Test func everythingIsKeptBetweenLaunches() {
        let shelf = Shelf()
        let first = shelf.launch()
        // A stack, LAST X, a register, the format, BEGIN, D.MY, a financial register, a
        // statistic, a cash flow and a program. Keys are named by their faces: f R/S is
        // P/R, g Rdn is GTO, g 7 is BEG and g 4 is D.MY.
        Self.press("f R/S 2 * g Rdn 00 f R/S", on: first)
        Self.press("f 4 g 7 g 4 7 STO 1 360 n .5 i", on: first)
        Self.press("1 ENTER 2 S+ 100 g PMT 6 ENTER 5 +", on: first)

        let second = shelf.launch()
        #expect(second.calculator == first.calculator)
        #expect(second.lcd == first.lcd)
        #expect(second.calculator.program.count == 8)
        #expect(second.calculator.begin && second.calculator.dayMonthYear)
        #expect(second.calculator.financial[0] == DecimalFloat(360))
        // The program still runs.
        var machine = Machine(calculator: second.calculator)
        machine.press("8 R/S")
        #expect(machine.calculator.x == DecimalFloat(16))
    }

    @Test func itWakesInRunModeWithNothingRunning() {
        let shelf = Shelf()
        let first = shelf.launch()
        Self.press("f R/S 1 +", on: first)
        #expect(first.calculator.programMode)

        let second = shelf.launch()
        #expect(!second.calculator.programMode)
        #expect(!second.calculator.running)
        #expect(second.calculator.program == first.calculator.program)
    }

    @Test func aPrefixHalfKeyedIsForgotten() {
        let shelf = Shelf()
        let first = shelf.launch()
        Self.press("5 STO", on: first)

        // The next key is another digit of the number being keyed, not the register to
        // store it in.
        let second = shelf.launch()
        Self.press("3", on: second)
        #expect(second.calculator.x == DecimalFloat(53))
        #expect(second.calculator.registers[3] == .zero)
    }

    @Test func savedStateThatCannotBeReadIsAFreshCalculator() {
        let shelf = Shelf()
        shelf.data = Data("not a calculator".utf8)
        #expect(shelf.launch().calculator == Calculator())
    }

    @Test func offIsKeptToo() {
        let shelf = Shelf()
        let first = shelf.launch()
        Self.press("4 ENTER ON", on: first)
        #expect(!first.calculator.isOn)

        let second = shelf.launch()
        #expect(!second.calculator.isOn)
        Self.press("ON", on: second)
        #expect(second.calculator.isOn)
        #expect(second.calculator.x == DecimalFloat(4))
    }
}
