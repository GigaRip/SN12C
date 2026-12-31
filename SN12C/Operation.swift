// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// A function that takes no further keys: one press, or a shift key and one press.
enum Fn: String, Codable, CaseIterable {
    case n, i, pv, pmt, fv, power, reciprocal, percentTotal, percentChange, percent
    case runStop, rollDown, swap, sigmaPlus, add, subtract, multiply, divide
    case amortize, interest, netPresentValue, round, rateOfReturn, bondPrice, bondYield
    case straightLine, sumOfYears, decliningBalance, clearSigma, clearFinancial, clearRegisters
    case twelveTimes, twelveDivide, firstFlow, nextFlow, flowCount, date, begin, end
    case sqrt, exp, ln, frac, int, daysBetween, dayMonthYear, monthDayYear, weightedMean
    case pse, xLessEqualY, xEqualZero, lastX, xEstimate, yEstimate, factorial
    case mean, standardDeviation, sigmaMinus

    static let plain: [Key: Fn] = [
        .n: .n, .i: .i, .pv: .pv, .pmt: .pmt, .fv: .fv, .yx: .power, .inv: .reciprocal,
        .percentT: .percentTotal, .deltaPercent: .percentChange, .percent: .percent,
        .rs: .runStop, .rollDown: .rollDown, .swap: .swap, .sigmaPlus: .sigmaPlus,
        .add: .add, .subtract: .subtract, .multiply: .multiply, .divide: .divide,
    ]
    static let gold: [Key: Fn] = [
        .n: .amortize, .i: .interest, .pv: .netPresentValue, .pmt: .round, .fv: .rateOfReturn,
        .yx: .bondPrice, .inv: .bondYield, .percentT: .straightLine, .deltaPercent: .sumOfYears,
        .percent: .decliningBalance, .sst: .clearSigma, .swap: .clearFinancial, .clx: .clearRegisters,
    ]
    static let blue: [Key: Fn] = [
        .n: .twelveTimes, .i: .twelveDivide, .pv: .firstFlow, .pmt: .nextFlow, .fv: .flowCount,
        .chs: .date, .d7: .begin, .d8: .end, .yx: .sqrt, .inv: .exp, .percentT: .ln,
        .deltaPercent: .frac, .percent: .int, .eex: .daysBetween, .d4: .dayMonthYear,
        .d5: .monthDayYear, .d6: .weightedMean, .rs: .pse, .swap: .xLessEqualY, .clx: .xEqualZero,
        .enter: .lastX, .d1: .xEstimate, .d2: .yEstimate, .d3: .factorial, .d0: .mean,
        .dot: .standardDeviation, .sigmaPlus: .sigmaMinus,
    ]

    private static let allCodes: [Fn: [String]] = {
        var codes: [Fn: [String]] = [:]
        for (key, fn) in plain { codes[fn] = [key.keycode] }
        // A digit key under a shift key is a function, and its code takes two positions.
        for (key, fn) in gold { codes[fn] = ["42", key.digit == nil ? key.keycode : " " + key.keycode] }
        for (key, fn) in blue { codes[fn] = ["43", key.digit == nil ? key.keycode : " " + key.keycode] }
        return codes
    }()

    var codes: [String] { Self.allCodes[self] ?? [] }

    /// 0 to 4 for the five financial keys.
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

/// The arithmetic a STO can do on a register.
enum Arithmetic: String, Codable {
    case add, subtract, multiply, divide

    static let keys: [Key: Arithmetic] = [.add: .add, .subtract: .subtract, .multiply: .multiply, .divide: .divide]

    var code: String {
        switch self {
        case .add: "40"
        case .subtract: "30"
        case .multiply: "20"
        case .divide: "10"
        }
    }
}

/// One instruction: what a program line holds, or what a key sequence does at once.
enum Op: Codable, Equatable {
    case digit(Int), dot, eex, chs, enter, clx
    case fn(Fn)
    /// R0 to R9 are 0 to 9, and R.0 to R.9 are 10 to 19.
    case sto(Int, Arithmetic?), rcl(Int)
    /// n, i, PV, PMT and FV are 0 to 4.
    case stoFinancial(Int), rclFinancial(Int)
    /// RCL g CFj and RCL g Nj.
    case rclFlow, rclFlowCount
    /// RCL g R/S, which the keyboard does not show: it checks n as RCL g CFj does and
    /// recalls nothing.
    case rclNothing
    /// RCL g 12× and RCL g 12÷: n as years, and i as a yearly rate.
    case rclYears, rclYearlyRate
    case fix(Int), sci
    case gto(Int)
    // These are never program lines.
    case gotoLine(Int), sst, bst, programMode, clearProgram, clearPrefix, memory, compound

    enum Parse {
        case incomplete
        case invalid
        case op(Op)
    }

    /// True for the instructions that act at once in Program mode and are never recorded.
    var isImmediate: Bool {
        switch self {
        case .gotoLine, .sst, .bst, .programMode, .clearProgram, .clearPrefix, .memory, .compound: true
        // D.MY and M.DY are set at once, even in Program mode.
        case .fn(.dayMonthYear), .fn(.monthDayYear): true
        // So is CLEAR REG carried out.
        case .fn(.clearRegisters): true
        default: false
        }
    }

    /// The keycodes a program line shows.
    var codes: [String] {
        switch self {
        case .digit(let digit): return [String(digit)]
        case .dot: return ["48"]
        case .eex: return ["26"]
        case .chs: return ["16"]
        case .enter: return ["36"]
        case .clx: return ["35"]
        case .fn(let fn): return fn.codes
        case .sto(let register, let arithmetic):
            if let arithmetic { return ["44", arithmetic.code, String(register)] }
            return register < 10 ? ["44", String(register)] : ["44", "48", String(register - 10)]
        case .rcl(let register):
            return register < 10 ? ["45", String(register)] : ["45", "48", String(register - 10)]
        case .stoFinancial(let index): return ["44", String(11 + index)]
        case .rclFinancial(let index): return ["45", String(11 + index)]
        case .rclYears: return ["45", "43", "11"]
        case .rclYearlyRate: return ["45", "43", "12"]
        case .rclFlow: return ["45", "43", "14"]
        case .rclFlowCount: return ["45", "43", "15"]
        case .rclNothing: return ["45", "43", "31"]
        case .fix(let places): return ["42", String(places)]
        case .sci: return ["42", "48"]
        case .gto(let line): return ["43", "33", DecimalFloat.padded(UInt64(line), to: 2)]
        default: return []
        }
    }

    /// What the keys pressed so far amount to.
    static func classify(_ keys: [Key]) -> Parse {
        guard let first = keys.first else { return .incomplete }
        let rest = Array(keys.dropFirst())
        switch first {
        case .shiftF:
            guard let key = rest.first else { return .incomplete }
            if let fn = Fn.gold[key] { return .op(.fn(fn)) }
            if let digit = key.digit { return .op(.fix(digit)) }
            switch key {
            case .dot: return .op(.sci)
            case .rs: return .op(.programMode)
            case .rollDown: return .op(.clearProgram)
            case .enter: return .op(.clearPrefix)
            // A key with no gold legend acts as it does on its own.
            default: return .invalid
            }
        case .shiftG:
            guard let key = rest.first else { return .incomplete }
            if key == .rollDown { return gotoLine(Array(rest.dropFirst())) }
            if let fn = Fn.blue[key] { return .op(.fn(fn)) }
            switch key {
            case .sst: return .op(.bst)
            case .d9: return .op(.memory)
            default: return .invalid
            }
        case .sto:
            guard let key = rest.first else { return .incomplete }
            if let digit = key.digit { return .op(.sto(digit, nil)) }
            if let index = key.financial { return .op(.stoFinancial(index)) }
            if key == .eex { return .op(.compound) }
            if key == .dot {
                guard rest.count > 1 else { return .incomplete }
                if let digit = rest[1].digit { return .op(.sto(10 + digit, nil)) }
                return .invalid
            }
            if let arithmetic = Arithmetic.keys[key] {
                guard rest.count > 1 else { return .incomplete }
                if let digit = rest[1].digit { return .op(.sto(digit, arithmetic)) }
                // R.0 to R.9 take no storage arithmetic, and the point alone is refused.
                if rest[1] == .dot { return .op(.sto(10, arithmetic)) }
                return .invalid
            }
            return .invalid
        case .rcl:
            guard let key = rest.first else { return .incomplete }
            if let digit = key.digit { return .op(.rcl(digit)) }
            if let index = key.financial { return .op(.rclFinancial(index)) }
            if key == .dot {
                guard rest.count > 1 else { return .incomplete }
                if let digit = rest[1].digit { return .op(.rcl(10 + digit)) }
                return .invalid
            }
            if key == .shiftG {
                guard rest.count > 1 else { return .incomplete }
                switch rest[1] {
                case .n: return .op(.rclYears)
                case .i: return .op(.rclYearlyRate)
                case .pmt: return .op(.rclFlow)
                case .fv: return .op(.rclFlowCount)
                case .rs: return .op(.rclNothing)
                default: return .invalid
                }
            }
            return .invalid
        default:
            guard rest.isEmpty else { return .invalid }
            if let digit = first.digit { return .op(.digit(digit)) }
            if let fn = Fn.plain[first] { return .op(.fn(fn)) }
            switch first {
            case .dot: return .op(.dot)
            case .eex: return .op(.eex)
            case .chs: return .op(.chs)
            case .enter: return .op(.enter)
            case .clx: return .op(.clx)
            case .sst: return .op(.sst)
            default: return .invalid
            }
        }
    }

    /// g GTO and two digits, or g GTO, the point and two digits to go to a line by hand.
    private static func gotoLine(_ keys: [Key]) -> Parse {
        // A decimal point anywhere among the digits makes it GTO . and is not a digit itself.
        let byHand = keys.contains(.dot)
        let digits = keys.filter { $0 != .dot }
        guard digits.allSatisfy({ $0.digit != nil }) else { return .invalid }
        guard digits.count == 2, let tens = digits[0].digit, let units = digits[1].digit else {
            return digits.count < 2 ? .incomplete : .invalid
        }
        let line = tens * 10 + units
        return .op(byHand ? .gotoLine(line) : .gto(line))
    }
}
