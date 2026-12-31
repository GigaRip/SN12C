// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation
import Testing
@testable import SN12C

/// Drives the calculator by key names, as the handbook's examples are written.
///
/// A key is named by what is printed on its face, and a shifted function by the shift
/// followed by that face, so `g yx` is √x. A run of digits, such as `123.4`, is keyed
/// one key at a time. `Rdn` is R↓, `x<>y` the exchange key, `D%` is Δ% and `S+` is Σ+.
struct Machine {
    var calculator = Calculator()

    private static let names: [String: Key] = [
        "0": .d0, "1": .d1, "2": .d2, "3": .d3, "4": .d4, "5": .d5, "6": .d6, "7": .d7, "8": .d8, "9": .d9,
        ".": .dot, "ENTER": .enter, "+": .add, "-": .subtract, "*": .multiply, "/": .divide,
        "f": .shiftF, "g": .shiftG, "STO": .sto, "RCL": .rcl, "CHS": .chs, "EEX": .eex,
        "n": .n, "i": .i, "PV": .pv, "PMT": .pmt, "FV": .fv, "yx": .yx, "1/x": .inv,
        "%T": .percentT, "D%": .deltaPercent, "%": .percent, "R/S": .rs, "SST": .sst,
        "Rdn": .rollDown, "x<>y": .swap, "CLx": .clx, "S+": .sigmaPlus, "ON": .on,
    ]

    static func keys(_ text: String) -> [Key] {
        text.split(separator: " ").flatMap { token -> [Key] in
            if let key = names[String(token)] { return [key] }
            return token.map { names[String($0)]! }
        }
    }

    /// Presses the keys, running any program they start to its end, and returns the display.
    @discardableResult
    mutating func press(_ text: String) -> String {
        for key in Self.keys(text) {
            calculator.press(key)
            finish()
        }
        return display
    }

    mutating func finish() {
        var steps = 0
        while calculator.running || calculator.pausing, steps < 2_000_000 {
            if calculator.pausing {
                calculator.pausing = false
                calculator.running = true
            }
            calculator.step()
            steps += 1
        }
    }

    /// What the display shows while the last of the keys is held down.
    mutating func hold(_ text: String) -> String {
        let keys = Self.keys(text)
        for key in keys.dropLast() { calculator.press(key) }
        calculator.keyDown(keys[keys.count - 1])
        let shown = display
        calculator.keyUp()
        finish()
        return shown
    }

    var display: String { calculator.lcd.text }
}

// Every display expected below is what HP's own firmware showed for the same keys,
// recorded with gentests.py in the firmware repository.

@Suite struct ArithmeticTests {
    @Test func stackArithmetic() {
        var m = Machine()
        #expect(m.press("1 ENTER 2 +") == "3.00")
        #expect(m.press("9 ENTER 17 + 4 - 4 /") == "5.50")
        #expect(m.press("2 g yx") == "1.41")
        #expect(m.press("g ENTER") == "2.00")
        #expect(m.press("3 ENTER 4 x<>y") == "3.00")
        #expect(m.press("Rdn") == "4.00")
    }

    @Test func percentages() {
        var m = Machine()
        #expect(m.press("200 ENTER 25 %") == "50.00")
        #expect(m.press("+") == "250.00")
        #expect(m.press("15.76 ENTER 14.12 D%") == "-10.41")
        #expect(m.press("250 ENTER 50 %T") == "20.00")
    }

    @Test func numberFunctions() {
        var m = Machine()
        #expect(m.press("5 g 3") == "120.00")
        #expect(m.press("2 ENTER 10 yx") == "1,024.00")
        #expect(m.press("4 1/x") == "0.25")
        #expect(m.press("1 g 1/x") == "2.72")
        #expect(m.press("g %T") == "1.00")
        #expect(m.press("3.75 g D%") == "0.75")
        #expect(m.press("3.75 g %") == "3.00")
        #expect(m.press("2 ENTER 3 / f PMT") == "0.67")
    }

    @Test func displayFormats() {
        var m = Machine()
        #expect(m.press("3.14159265 f 4") == "3.1416")
        #expect(m.press("f 9") == "3.141592650")
        #expect(m.press("f .") == "3.141592 00")
        #expect(m.press("f 2") == "3.14")
        #expect(m.press("1 EEX 12 ENTER") == "1.000000 12")
        #expect(m.press("12345.678 CHS") == "-12,345.678")
    }

    @Test func registers() {
        var m = Machine()
        #expect(m.press("5 STO 1 3 STO + 1 RCL 1") == "8.00")
        #expect(m.press("7 STO . 5 CLx RCL . 5") == "7.00")
        #expect(m.press("2 STO * 1 RCL 1") == "16.00")
        #expect(m.press("4 STO / 1 RCL 1") == "4.00")
        #expect(m.press("1 STO - 1 RCL 1") == "3.00")
    }
}

@Suite struct FinancialTests {
    @Test func aMortgagePayment() {
        var m = Machine()
        #expect(m.press("f CLx 360 n .5 i 100000 PV PMT") == "-599.55")
        #expect(m.press("g 7 PMT") == "-596.57")
        #expect(m.press("g 8 PMT") == "-599.55")
    }

    @Test func solvingForTheOtherFour() {
        var m = Machine()
        #expect(m.press("f CLx 1 i 1000 CHS PV 2000 FV n") == "70.00")
        #expect(m.press("f CLx 12 n 1000 CHS PV 1200 FV i") == "1.53")
        #expect(m.press("f CLx 10 n 5 i 100 CHS PMT PV") == "772.17")
        #expect(m.press("f CLx 10 n 5 i 100 CHS PMT FV") == "1,257.79")
        #expect(m.press("30 g n") == "360.00")
        #expect(m.press("6 g i") == "0.50")
    }

    @Test func amortization() {
        var m = Machine()
        #expect(m.press("f CLx 360 n .5 i 100000 PV PMT 12 f n") == "-5,966.60")
        #expect(m.press("x<>y") == "-1,228.00")
        #expect(m.press("RCL PV") == "98,772.00")
        #expect(m.press("RCL n") == "372.00")
    }

    @Test func simpleInterest() {
        var m = Machine()
        #expect(m.press("f CLx 60 n 7 i 450 CHS PV f i") == "5.25")
        #expect(m.press("Rdn") == "450.00")
        #expect(m.press("Rdn") == "5.18")
    }

    @Test func netPresentValueAndRateOfReturn() {
        var m = Machine()
        #expect(m.press("f CLx 1000 CHS g PV 300 g PMT 400 g PMT 500 g PMT 10 i f PV") == "-21.04")
        #expect(m.press("f FV") == "8.90")
        #expect(m.press("RCL n") == "3.00")
    }

    @Test func groupedCashFlows() {
        var m = Machine()
        #expect(m.press("f CLx 5000 CHS g PV 1500 g PMT 3 g FV 2000 g PMT 8 i f PV") == "335.71")
        #expect(m.press("f FV") == "10.85")
    }

    @Test func straightLineSumOfYearsAndDecliningBalance() {
        var m = Machine()
        #expect(m.press("f CLx 10000 PV 500 FV 5 n 1 f %T") == "1,900.00")
        #expect(m.press("x<>y") == "7,600.00")
        #expect(m.press("2 f D%") == "2,533.33")
        #expect(m.press("x<>y") == "3,800.00")
        #expect(m.press("200 i 1 f %") == "4,000.00")
        #expect(m.press("x<>y") == "5,500.00")
    }

    @Test func bondPriceAndYield() {
        var m = Machine()
        #expect(m.press("f CLx 4.75 i 6.75 PMT 4.282004 ENTER 6.042018 f yx") == "120.38")
        #expect(m.press("+") == "123.07")
        #expect(m.press("f CLx 122.125 PV 6.75 PMT 4.282004 ENTER 6.042018 f 1/x") == "4.60")
    }
}

@Suite struct CalendarTests {
    @Test func aDateSomeDaysOn() {
        var m = Machine()
        #expect(m.press("4.192004 ENTER 30 g CHS") == "5,19,2004 3")
        #expect(m.press("g 4 19.042004 ENTER 30 g CHS") == "19,05,2004 3")
        #expect(m.press("g 5") == "19.05")
    }

    @Test func daysBetweenDates() {
        var m = Machine()
        #expect(m.press("1.012000 ENTER 12.252000 g EEX") == "359.00")
        #expect(m.press("x<>y") == "354.00")
    }

    @Test func aDateThatDoesNotExist() {
        var m = Machine()
        #expect(m.press("2.302001 ENTER 1 g CHS") == "Error 8")
    }
}

@Suite struct StatisticsTests {
    @Test func meanAndDeviation() {
        var m = Machine()
        #expect(m.press("f SST 1 ENTER 2 S+ 3 ENTER 4 S+ 5 ENTER 7 S+") == "3.00")
        #expect(m.press("g 0") == "4.33")
        #expect(m.press("x<>y") == "3.00")
        #expect(m.press("g .") == "2.52")
        #expect(m.press("x<>y") == "2.00")
    }

    @Test func estimatesAndCorrelation() {
        var m = Machine()
        #expect(m.press("f SST 1 ENTER 2 S+ 3 ENTER 4 S+ 5 ENTER 7 S+ 4 g 2") == "2.74")
        #expect(m.press("x<>y") == "0.99")
        #expect(m.press("4 g 1") == "5.60")
        #expect(m.press("9 ENTER 9 g S+ RCL 1") == "2.00")
    }

    @Test func weightedMean() {
        var m = Machine()
        #expect(m.press("f SST 3 ENTER 1 S+ 4 ENTER 2 S+ 5 ENTER 7 S+ g 6") == "4.60")
    }

    @Test func tooFewPoints() {
        var m = Machine()
        #expect(m.press("f SST g 0") == "Error 2")
    }

    @Test func correlationOfVeryLargePointsOverflows() {
        // The squares of these numbers are past the largest number, and r comes from the
        // root of a number near 1E252. The HP-12C's square root halves an exponent of 250
        // or more wrongly, which leaves r past the largest number as well.
        var m = Machine()
        #expect(m.press("f SST 2.05 CHS EEX 55 ENTER 9.56 EEX 70 S+ 8.71 CHS EEX 3 g 2 x<>y") == "9.999999 99")
        #expect(m.press("f SST 4.62 EEX 90 ENTER 3.86 EEX 55 S+ 9.83 CHS EEX 13 g 2 x<>y") == "-9.999999 99")
    }

    @Test func correlationOfVerySmallPointsUnderflows() {
        // The same fault with an exponent below -250 leaves r too small to hold.
        var m = Machine()
        #expect(m.press("f SST 1.22 CHS EEX 53 CHS ENTER 6.31 EEX 77 CHS S+ 4.90 EEX 56 g 2 x<>y") == "0.00")
    }

    @Test func correlationOfLargePointsShortOfTheFault() {
        // Roots of numbers up to 1E249 are right, and r stays between -1 and 1.
        var m = Machine()
        #expect(m.press("f SST 2 EEX 60 ENTER 3 EEX 60 S+ 5 g 2 x<>y") == "-1.00")
    }
}

@Suite struct ProgramTests {
    @Test func aProgramThatDoubles() {
        var m = Machine()
        #expect(m.press("f R/S f Rdn 2") == "01-      2")
        #expect(m.press("*") == "02-     20")
        #expect(m.press("g Rdn 00") == "03-43,33 00")
        #expect(m.press("f R/S 5 R/S") == "10.00")
        #expect(m.press("21 R/S") == "42.00")
    }

    @Test func aSteppedPauseDoesNotRunOn() {
        var m = Machine()
        // 01 PSE, 02 1, 03 +. Stepping the pause leaves the program stopped on line 02.
        m.press("f R/S f Rdn g R/S 1 + f R/S f Rdn")
        #expect(m.press("5 SST") == "5.00")
        #expect(m.calculator.pc == 2)
        #expect(!m.calculator.pausing)
    }

    @Test func memoryGrowsBySevenLines() {
        var m = Machine()
        #expect(m.press("f R/S f Rdn 1 2 3 4 5 6 7 8") == "08-      8")
        #expect(m.press("9") == "09-      9")
    }

    @Test func aConditionalSkipsALine() {
        var m = Machine()
        #expect(m.press("f R/S f Rdn g CLx 1 2 g Rdn 00 f R/S 0 R/S") == "12.00")
        #expect(m.press("5 R/S") == "2.00")
    }

    @Test func steppingThroughAProgram() {
        var m = Machine()
        #expect(m.press("f R/S f Rdn 2 * g Rdn 00 f R/S 4 SST") == "42.")
        #expect(m.press("SST") == "0.00")
        #expect(m.press("SST") == "0.00")
    }
}
