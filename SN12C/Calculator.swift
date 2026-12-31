// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// The 39 physical keys, named by their primary legend.
enum Key: String, CaseIterable, Codable, Hashable {
    case n, i, pv, pmt, fv, chs, d7, d8, d9, divide
    case yx, inv, percentT, deltaPercent, percent, eex, d4, d5, d6, multiply
    case rs, sst, rollDown, swap, clx, enter, d1, d2, d3, subtract
    case on, shiftF, shiftG, sto, rcl, d0, dot, sigmaPlus, add

    /// Keycode shown in Program mode: the digit for digit keys, otherwise row then column.
    var keycode: String {
        if let digit { return String(digit) }
        switch self {
        case .n: return "11"
        case .i: return "12"
        case .pv: return "13"
        case .pmt: return "14"
        case .fv: return "15"
        case .chs: return "16"
        case .divide: return "10"
        case .yx: return "21"
        case .inv: return "22"
        case .percentT: return "23"
        case .deltaPercent: return "24"
        case .percent: return "25"
        case .eex: return "26"
        case .multiply: return "20"
        case .rs: return "31"
        case .sst: return "32"
        case .rollDown: return "33"
        case .swap: return "34"
        case .clx: return "35"
        case .enter: return "36"
        case .subtract: return "30"
        case .on: return "41"
        case .shiftF: return "42"
        case .shiftG: return "43"
        case .sto: return "44"
        case .rcl: return "45"
        case .dot: return "48"
        case .sigmaPlus: return "49"
        default: return "40"
        }
    }

    /// Value of the key when used as a digit.
    var digit: Int? {
        switch self {
        case .d0: 0
        case .d1: 1
        case .d2: 2
        case .d3: 3
        case .d4: 4
        case .d5: 5
        case .d6: 6
        case .d7: 7
        case .d8: 8
        case .d9: 9
        default: nil
        }
    }

    /// 0 to 4 for the five financial keys: n, i, PV, PMT and FV.
    var financial: Int? {
        switch self {
        case .n: 0
        case .i: 1
        case .pv: 2
        case .pmt: 3
        case .fv: 4
        default: nil
        }
    }
}

/// What the LCD shows: a sign position plus ten digit positions, and annunciators.
struct LCD: Equatable {
    struct Cell: Equatable {
        var char: Character = " "
        var dot = false
        var comma = false
    }

    static let cellCount = 11

    var cells = [Cell](repeating: Cell(), count: LCD.cellCount)
    var user = false
    var f = false
    var g = false
    var rad = false
    var grad = false
    var complex = false
    var prgm = false
    /// On the glass, which all the Voyager calculators share, and lit only by the self-test.
    var begin = false
    var dmy = false

    /// What the self-test ends on: every segment, comma and annunciator.
    static var everythingLit: LCD {
        var display = LCD()
        display.cells[0].char = "-"
        for index in 1..<cellCount {
            display.cells[index] = Cell(char: "8", dot: false, comma: true)
        }
        display.user = true
        display.f = true
        display.g = true
        display.begin = true
        display.grad = true
        display.dmy = true
        display.complex = true
        display.prgm = true
        return display
    }

    /// Plain-text rendering with surrounding blanks trimmed, such as `"-1.2346"` or `"A      2  3"`.
    var text: String {
        var s = ""
        for cell in cells {
            if cell.dot && cell.char == " " {
                s += " ."
            } else {
                s.append(cell.char)
                if cell.dot { s += "." }
                if cell.comma { s += "," }
            }
        }
        return s.trimmingCharacters(in: .whitespaces)
    }
}

/// HP-12C calculator engine.
struct Calculator: Codable, Equatable {
    enum Transient: Codable, Equatable {
        case text(String)
        /// A program line shown in Run mode while SST, BST or R/S is held.
        case line(Int)
    }

    /// What a key held in Run mode will do when it is released.
    enum HeldAction: String, Codable {
        /// SST: execute the line on display.
        case step
        /// R/S: start the program.
        case run
    }

    /// A date as DATE leaves it on the display, with the day of the week, until the next key.
    struct ShownDate: Codable, Equatable {
        var first: Int
        var second: Int
        var year: Int
        var weekday: Int
    }

    struct CalcError: Error {
        let code: Int
    }

    /// The lines of program memory a 12C starts with, and the most it can have.
    static let initialLines = 8
    static let maximumLines = 99
    /// Each seven more lines take one storage register, from R.9 down.
    static let linesPerRegister = 7

    var x = DecimalFloat.zero
    var y = DecimalFloat.zero
    var z = DecimalFloat.zero
    var t = DecimalFloat.zero
    var lastX = DecimalFloat.zero

    /// R0 to R9, and R.0 to R.9 as 10 to 19. Only the first `registerCount` exist.
    var registers = [DecimalFloat](repeating: .zero, count: 20)
    /// The financial registers: n, i, PV, PMT and FV.
    var financial = [DecimalFloat](repeating: .zero, count: 5)
    /// N0 to N20: how many times in a row each cash flow occurs.
    var flowCounts = [DecimalFloat](repeating: .one, count: 21)

    /// Payments fall at the beginning of each period.
    var begin = false
    /// Dates are keyed and shown day first.
    var dayMonthYear = false
    /// The C annunciator: interest for an odd period is compounded.
    var compound = false
    var places = 2
    var scientific = false

    /// Program memory. Line n holds `program[n - 1]`; line 00 is the top of memory.
    /// Every line not yet keyed in holds GTO 00.
    var program = [Op](repeating: .gto(0), count: Calculator.initialLines)
    /// The current line: shown in Program mode, and the next to execute in Run mode.
    var pc = 0
    var programMode = false
    var running = false
    /// Set by PSE so the app can hold the display for a moment before continuing.
    var pausing = false

    /// Keys pressed so far towards the instruction being keyed in.
    var entryKeys: [Key] = []
    var entering = false
    var entry = NumberEntry()
    var liftEnabled = true
    /// Set by a financial key that stored or calculated: the next financial key calculates.
    var financialPending = false

    var error: Int?
    /// Continuous Memory has just been reset.
    var powerError = false
    /// What the display shows only while a key is down.
    var transient: Transient?
    var shownDate: ShownDate?
    var heldAction: HeldAction?
    var isOn = true
    /// Set by ON `.`: the decimal point shows as a comma and the digit separators as points.
    var marksSwapped = false
    /// Set while the ON press that switched the calculator on is still down: true until
    /// another key has been pressed with it, false after.
    var wakingWithOn: Bool?
    /// Set by ON `×`, the self-test: every segment and annunciator shows until a key is pressed.
    var selfTest: Bool?

    /// How many of R0 to R.9 exist: program lines past the first eight take them.
    var registerCount: Int { 20 - (program.count - Self.initialLines) / Self.linesPerRegister }

    // MARK: - Key handling

    /// A key pressed and released at once. Displays that exist only while a key is held
    /// are gone afterwards; use `keyDown` and `keyUp` to see them.
    @discardableResult
    mutating func press(_ key: Key) -> Bool {
        let handled = keyDown(key)
        keyUp()
        return handled
    }

    /// The key is released: held displays go away, and SST and R/S now act.
    mutating func keyUp() {
        wakingWithOn = nil
        transient = nil
        switch heldAction {
        case .step:
            step()
            // SST takes one line and stops, and a PSE that was stepped is over with it.
            running = false
            pausing = false
        case .run:
            running = true
        case nil: break
        }
        heldAction = nil
    }

    /// The key goes down. Returns false if the key did nothing.
    @discardableResult
    mutating func keyDown(_ key: Key) -> Bool {
        transient = nil
        heldAction = nil
        pausing = false
        if key == .on {
            shownDate = nil
            isOn.toggle()
            entryKeys = []
            error = nil
            powerError = false
            entering = false
            programMode = false
            running = false
            wakingWithOn = isOn
            selfTest = nil
            return true
        }
        guard isOn else { return true }
        if wakingWithOn != nil {
            if wakingWithOn == true {
                // ON `.` swaps the point and the comma, ON `×` shows the self-test's
                // display, and ON `−` resets Continuous Memory.
                if key == .dot { marksSwapped.toggle() }
                if key == .multiply { selfTest = true }
                if key == .subtract {
                    self = Calculator()
                    powerError = true
                }
            }
            wakingWithOn = false
            return true
        }
        if selfTest == true {
            // The key that ends the self-test's display does nothing else.
            selfTest = nil
            return true
        }
        if powerError {
            powerError = false
            return true
        }
        if error != nil {
            error = nil
            entryKeys = []
            return true
        }
        if running {
            // Any key halts a running program.
            running = false
            return true
        }
        return handle(key)
    }

    /// Adds a key to the sequence being keyed in, and acts once it makes a whole instruction.
    private mutating func handle(_ key: Key) -> Bool {
        if key == .shiftF || key == .shiftG {
            // RCL g waits for CFj or Nj. Anywhere else a shift key starts afresh.
            if key == .shiftG, entryKeys == [.rcl] {
                entryKeys.append(.shiftG)
            } else {
                entryKeys = [key]
            }
            return true
        }
        // A date stays on the display through a shift key, until a key acts.
        shownDate = nil
        entryKeys.append(key)
        switch Op.classify(entryKeys) {
        case .incomplete:
            return true
        case .invalid:
            // A key that doesn't belong to the sequence ends it and acts on its own.
            let hadPrefix = entryKeys.count > 1
            entryKeys = []
            return hadPrefix ? handle(key) : false
        case .op(let op):
            entryKeys = []
            if programMode { return programEntry(op) }
            keyboard(op)
            return true
        }
    }

    /// Executes an instruction keyed in Run mode.
    mutating func keyboard(_ op: Op) {
        do {
            switch op {
            case .gotoLine(let line), .gto(let line):
                financialPending = false
                endEntry()
                guard line <= program.count else { throw CalcError(code: 4) }
                pc = line
            case .sst:
                // A financial key left ready to calculate stays ready for the stepped line.
                transient = .line(nextLine)
                heldAction = .step
            case .bst:
                financialPending = false
                endEntry()
                pc = pc == 0 ? program.count : pc - 1
                transient = .line(pc)
            case .programMode:
                financialPending = false
                endEntry()
                programMode = true
            case .clearProgram:
                // In Run mode this only goes to line 00.
                financialPending = false
                endEntry()
                pc = 0
            case .clearPrefix:
                financialPending = false
                endEntry()
                transient = .text(DecimalFloat.padded(x.mantissa, to: 10))
            case .memory:
                financialPending = false
                endEntry()
                transient = .text(memoryText)
            case .compound:
                financialPending = false
                endEntry()
                compound.toggle()
            case .fn(.runStop):
                // As with SST, a financial key left ready to calculate stays ready for the
                // line the program starts on.
                endEntry()
                transient = .line(nextLine)
                heldAction = .run
            default:
                try perform(op)
            }
        } catch let failure as CalcError {
            error = failure.code
            entering = false
        } catch {}
    }

    // MARK: - Stack

    /// The line that will execute next: from line 00, line 01.
    var nextLine: Int { pc == 0 ? 1 : pc }

    mutating func endEntry() {
        entering = false
    }

    mutating func lift() {
        t = z
        z = y
        y = x
    }

    /// A number keyed in or recalled: the stack lifts unless the last operation disabled it.
    mutating func push(_ value: DecimalFloat) {
        if liftEnabled { lift() }
        x = value
        liftEnabled = true
    }

    /// The result of a one-number function replaces X.
    mutating func unary(_ result: DecimalFloat) {
        lastX = x
        x = result
    }

    /// The result of a two-number function replaces X and Y, and the stack drops.
    mutating func binary(_ result: DecimalFloat) {
        lastX = x
        x = result
        y = z
        z = t
    }

    /// A result rounded to ten digits. Past either end of the range it is held there.
    func rounded(_ value: DD) -> DecimalFloat { DecimalFloat.rounded(value).value }

    // MARK: - Digit entry

    mutating func beginEntry() {
        guard !entering else { return }
        push(.zero)
        entry = NumberEntry()
        entering = true
    }

    mutating func updateEntry() {
        let result = entry.evaluated
        // A zero has no sign, however it was arrived at.
        if result.value.isZero { entry.negative = false }
        x = result.value
        liftEnabled = true
        // A number keyed past either end of the range ends digit entry there, as the
        // largest number or as zero.
        let underflowed = result.value.isZero && entry.exponent != nil && entry.mantissa.contains { $0 > "0" && $0 <= "9" }
        if result.overflow || underflowed { entering = false }
    }

    mutating func enterDigit(_ digit: Int) {
        if entering, entry.exponent == nil, entry.digitCount >= 10 { return }
        beginEntry()
        if let exponent = entry.exponent {
            entry.exponent = String((exponent + String(digit)).suffix(2))
        } else {
            entry.mantissa += String(digit)
        }
        updateEntry()
    }

    mutating func enterPoint() {
        beginEntry()
        guard entry.exponent == nil, !entry.mantissa.contains(".") else { return }
        entry.mantissa += entry.mantissa.isEmpty ? "0." : "."
        updateEntry()
    }

    /// EEX. With no number keyed in, the mantissa is taken to be 1. It is ignored when the
    /// mantissa has more than seven digits before the point.
    mutating func enterExponent() {
        if entering {
            guard entry.exponent == nil else { return }
            if entry.value.isZero {
                // An exponent with no mantissa, or a mantissa of zero, is taken to be of 1.
                entry.mantissa = "1"
            } else if entry.integerDigitCount > 7 {
                return
            }
        } else {
            beginEntry()
            entry.mantissa = "1"
        }
        entry.exponent = "00"
        updateEntry()
    }

    mutating func clearX() {
        x = .zero
        entering = false
        liftEnabled = false
    }

    // MARK: - Display

    /// Numbers and program lines with the point and the comma exchanged, after ON `.`.
    private func marked(_ cells: [LCD.Cell]) -> [LCD.Cell] {
        guard marksSwapped else { return cells }
        return cells.map { LCD.Cell(char: $0.char, dot: $0.comma, comma: $0.dot) }
    }

    /// The number with an exponent: seven digits of the mantissa, cut off and not rounded.
    private func scientificCells(_ value: DecimalFloat) -> [LCD.Cell] {
        let digits = DecimalFloat.padded(value.mantissa, to: 10)
        return DecimalFloat.layout(
            negative: value.negative, integer: String(digits.prefix(1)), fraction: String(digits.dropFirst().prefix(6)),
            exponent: (value.exponent < 0, DecimalFloat.padded(UInt64(abs(value.exponent)), to: 2)))
    }

    /// The number as the display format shows it. A number that the format would round
    /// to zero is shown with as many more places as it takes not to, and one too small
    /// even for nine places with an exponent.
    func cells(for value: DecimalFloat) -> [LCD.Cell] {
        if scientific || value.exponent > 9 { return scientificCells(value) }
        if value.isZero { return value.cells(format: .fix, places: places) }
        for shown in places...9 where !value.rounded(decimalPlaces: shown).isZero {
            return value.cells(format: .fix, places: shown)
        }
        return scientificCells(value)
    }

    /// The MEM display: the lines of program memory and the storage registers there are.
    var memoryText: String {
        "P-" + DecimalFloat.padded(UInt64(program.count), to: 2) + "  r-" + DecimalFloat.padded(UInt64(registerCount), to: 2)
    }

    /// A date with its day of the week, as DATE shows it: 1 is Monday.
    private func cells(for date: ShownDate) -> [LCD.Cell] {
        var cells = [LCD.Cell](repeating: LCD.Cell(), count: LCD.cellCount)
        cells[10].char = Character(String(date.weekday))
        for (offset, digit) in DecimalFloat.padded(UInt64(date.year), to: 4).enumerated() { cells[5 + offset].char = digit }
        for (offset, digit) in DecimalFloat.padded(UInt64(date.second), to: 2).enumerated() { cells[3 + offset].char = digit }
        cells[4].comma = true
        let first = Array(String(date.first))
        for (offset, digit) in first.enumerated() { cells[3 - first.count + offset].char = digit }
        cells[2].comma = true
        return cells
    }

    /// True while the display should blink: the 12C's "running" does.
    var blinking: Bool { isOn && running && transient == nil }

    var lcd: LCD {
        var display = LCD()
        // Switched on, the display stays blank until ON is let go.
        guard isOn, wakingWithOn == nil else { return display }
        if selfTest == true { return .everythingLit }
        var shownLine: Int?
        if case .line(let line) = transient { shownLine = line }
        display.f = entryKeys.last == .shiftF
        display.g = entryKeys.last == .shiftG
        display.begin = begin
        display.dmy = dayMonthYear
        display.complex = compound
        // A line shown in Run mode, by SST or by R/S, does not light PRGM.
        display.prgm = programMode

        var text: String?
        if powerError {
            text = " Pr Error"
        } else if let error {
            text = " Error \(error)"
        } else if case .text(let message) = transient {
            text = message
        }
        // "R" is the raised r of "running", a different shape from the r in "Error".
        if text == nil, running, shownLine == nil { text = " Running" }
        if let text {
            for (i, ch) in text.prefix(LCD.cellCount - 1).enumerated() { display.cells[i + 1].char = ch }
        } else if programMode || shownLine != nil {
            display.cells = marked(lineCells(shownLine ?? pc))
        } else if let shownDate {
            display.cells = marked(cells(for: shownDate))
        } else if entering {
            display.cells = marked(entry.cells)
        } else {
            display.cells = marked(cells(for: x))
        }
        return display
    }
}
