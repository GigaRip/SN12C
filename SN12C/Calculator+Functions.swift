// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// What each instruction does.
extension Calculator {
    /// Executes an instruction, from the keyboard or from a program line. It returns
    /// whether the answer went past the largest number, which stops a running program.
    @discardableResult
    mutating func perform(_ op: Op, inProgram: Bool = false) throws -> Bool {
        var overflowed = false
        let solving = financialPending
        financialPending = false
        switch op {
        case .digit(let digit):
            enterDigit(digit)
        case .dot:
            enterPoint()
        case .eex:
            enterExponent()
        case .chs:
            if entering {
                if entry.exponent != nil {
                    entry.exponentNegative.toggle()
                } else {
                    entry.negative.toggle()
                }
                updateEntry()
            } else {
                x = x.negated
                liftEnabled = true
            }
        case .enter:
            endEntry()
            lift()
            liftEnabled = false
        case .clx:
            clearX()
        case .sto(let register, let arithmetic):
            endEntry()
            if let arithmetic {
                // Only R0 to R4 take storage arithmetic.
                guard register <= 4 else { throw CalcError(code: 4) }
                let current = registers[register]
                let result: (value: DecimalFloat, overflow: Bool)
                switch arithmetic {
                case .add: result = DecimalFloat.add(current, x)
                case .subtract: result = DecimalFloat.subtract(current, x)
                case .multiply: result = DecimalFloat.multiply(current, x)
                case .divide:
                    guard let quotient = DecimalFloat.divide(current, x) else { throw CalcError(code: 0) }
                    result = quotient
                }
                guard !result.overflow else { throw CalcError(code: 1) }
                registers[register] = result.value
            } else {
                guard register < registerCount else { throw CalcError(code: 6) }
                registers[register] = x
            }
            liftEnabled = true
        case .rcl(let register):
            endEntry()
            guard register < registerCount else { throw CalcError(code: 6) }
            push(registers[register])
        case .stoFinancial(let index):
            endEntry()
            // The same as pressing the key itself to store.
            financial[index] = x
            liftEnabled = false
            financialPending = true
        case .rclFinancial(let index):
            endEntry()
            push(financial[index])
        case .rclYears:
            endEntry()
            push(DecimalFloat.divide(financial[0], DecimalFloat(12))!.value)
        case .rclYearlyRate:
            endEntry()
            push(DecimalFloat.multiply(financial[1], DecimalFloat(12)).value)
        case .rclFlow:
            endEntry()
            let index = try flowIndex()
            push(try flow(index))
            financial[0] = DecimalFloat(index - 1)
        case .rclFlowCount:
            endEntry()
            push(flowCounts[try flowIndex()])
        case .rclNothing:
            // With n at zero the stack lifts as for a recall, and X stays as it was. With
            // n at one or more the HP-12C does not come back, which is not copied here.
            endEntry()
            _ = try flowIndex()
            push(x)
        case .fix(let digits):
            endEntry()
            places = digits
            scientific = false
        case .sci:
            endEntry()
            scientific = true
        case .fn(let fn):
            try function(fn, solving: solving, inProgram: inProgram, overflowed: &overflowed)
        default:
            break
        }
        return overflowed
    }

    /// X rounded to what the display shows, as RND and AMORT round.
    func roundedForDisplay(_ value: DecimalFloat) -> DecimalFloat {
        // With an exponent showing, nothing is rounded.
        scientific ? value : value.rounded(decimalPlaces: places)
    }

    private func result(_ real: Firmware.RealResult, _ overflowed: inout Bool) throws -> DecimalFloat {
        if let code = real.error { throw CalcError(code: code) }
        if real.overflow { overflowed = true }
        return real.value
    }

    private func result(_ sum: (value: DecimalFloat, overflow: Bool), _ overflowed: inout Bool) -> DecimalFloat {
        if sum.overflow { overflowed = true }
        return sum.value
    }

    private mutating func function(_ fn: Fn, solving: Bool, inProgram: Bool, overflowed: inout Bool) throws {
        if let index = fn.financial {
            try financialKey(index, solving: solving)
            return
        }
        endEntry()
        var lifts: Bool? = true
        switch fn {
        case .add:
            binary(result(DecimalFloat.add(y, x), &overflowed))
        case .subtract:
            binary(result(DecimalFloat.subtract(y, x), &overflowed))
        case .multiply:
            binary(result(DecimalFloat.multiply(y, x), &overflowed))
        case .divide:
            guard let quotient = DecimalFloat.divide(y, x) else { throw CalcError(code: 0) }
            binary(result(quotient, &overflowed))
        case .power:
            binary(try result(Firmware.realPower(y: y, x: x), &overflowed))
        case .reciprocal:
            unary(try result(Firmware.realReciprocal(x), &overflowed))
        case .sqrt:
            unary(try result(Firmware.realSqrt(x), &overflowed))
        case .exp:
            unary(try result(Firmware.realExp(x), &overflowed))
        case .ln:
            unary(try result(Firmware.realLn(x), &overflowed))
        case .percent:
            unary(try result(Firmware.realPercent(y: y, x: x), &overflowed))
        case .percentChange:
            unary(try result(Firmware.realPercentChange(y: y, x: x), &overflowed))
        case .percentTotal:
            unary(try result(Firmware.realPercentTotal(y: y, x: x), &overflowed))
        case .frac:
            unary(x.fractionalPart)
        case .int:
            unary(x.integerPart)
        case .round:
            unary(roundedForDisplay(x))
        case .factorial:
            guard x.isInteger, !x.negative else { throw CalcError(code: 0) }
            // Past 69! the answer is the largest number there is.
            if let value = x.integerMagnitude, value <= 69 {
                unary(try result(Firmware.realFactorial(x), &overflowed))
            } else {
                unary(.largest)
                overflowed = true
            }
        case .rollDown:
            (x, y, z, t) = (y, z, t, x)
        case .swap:
            (x, y) = (y, x)
        case .lastX:
            push(lastX)
        case .xLessEqualY:
            if DecimalFloat.compare(x, y) > 0 { inProgram ? skipLine() : skipLineFromKeyboard() }
            lifts = nil
        case .xEqualZero:
            if !x.isZero { inProgram ? skipLine() : skipLineFromKeyboard() }
            lifts = nil
        case .begin:
            // BEG and END leave a financial key ready to calculate again.
            begin = true
            financialPending = solving
            lifts = nil
        case .end:
            begin = false
            financialPending = solving
            lifts = nil
        case .dayMonthYear:
            dayMonthYear = true
            lifts = nil
        case .monthDayYear:
            dayMonthYear = false
            lifts = nil
        case .pse:
            pausing = inProgram
            lifts = nil
        case .runStop:
            lifts = nil

        // Statistics.
        case .sigmaPlus, .sigmaMinus:
            try accumulate(removing: fn == .sigmaMinus)
            lifts = false
        case .mean:
            let n = Extended(registers[1])
            guard !n.isZero else { throw CalcError(code: 2) }
            pushPair(x: (Extended(registers[2]) / n).result.value, y: (Extended(registers[4]) / n).result.value)
        case .standardDeviation:
            // n times the sum of squares, less the square of the sum, is divided by n and
            // then by n less one. That is rounded to ten digits before its root is taken.
            let sums = sums
            let less = sums.n - Extended(.one)
            guard !sums.n.isZero, !less.isZero else { throw CalcError(code: 2) }
            let varianceX = (sums.m / sums.n / less).roundedToTen
            let varianceY = (sums.nn / sums.n / less).roundedToTen
            guard !varianceX.negative, !varianceY.negative else { throw CalcError(code: 2) }
            pushPair(x: varianceX.squareRoot.result.value, y: varianceY.squareRoot.result.value)
        case .yEstimate, .xEstimate:
            let value = Extended(x)
            let sums = sums
            // The product is rounded to ten digits before its root is taken.
            let product = (sums.m * sums.nn).roundedToTen
            guard !product.isZero, !product.negative else { throw CalcError(code: 2) }
            let correlation = sums.p / product.squareRoot
            let estimate: Extended
            if fn == .yEstimate {
                guard !sums.m.isZero, !sums.n.isZero else { throw CalcError(code: 2) }
                estimate = (sums.m * sums.sumY + sums.p * (sums.n * value - sums.sumX)) / sums.m / sums.n
            } else {
                // The same line, read the other way.
                guard !sums.p.isZero, !sums.n.isZero else { throw CalcError(code: 2) }
                estimate = (sums.p * sums.sumX + sums.m * (sums.n * value - sums.sumY)) / sums.p / sums.n
            }
            // The estimate replaces X, and the correlation coefficient goes in above it.
            lastX = x
            t = z
            z = y
            y = correlation.result.value
            x = estimate.result.value
        case .weightedMean:
            let weights = Extended(registers[2])
            guard !weights.isZero else { throw CalcError(code: 2) }
            push((Extended(registers[6]) / weights).result.value)
        case .clearSigma:
            for index in 1...6 { registers[index] = .zero }
            x = .zero
            y = .zero
            z = .zero
            t = .zero
        case .clearFinancial:
            financial = [DecimalFloat](repeating: .zero, count: 5)
            lifts = nil
        case .clearRegisters:
            registers = [DecimalFloat](repeating: .zero, count: 20)
            financial = [DecimalFloat](repeating: .zero, count: 5)
            flowCounts = [DecimalFloat](repeating: .one, count: 21)
            x = .zero
            y = .zero
            z = .zero
            t = .zero
            lastX = .zero
            // It also sends the program back to line 00.
            pc = 0

        // Finance and the calendar.
        case .twelveTimes:
            // Past the largest number is Error 1, as for storage arithmetic, and the next
            // number keyed in replaces X.
            let years = DecimalFloat.multiply(x, DecimalFloat(12))
            guard !years.overflow else {
                liftEnabled = false
                throw CalcError(code: 1)
            }
            // 12× and 12÷ leave LSTx as it was.
            let before = lastX
            unary(years.value)
            lastX = before
            financial[0] = x
            financialPending = true
            lifts = false
        case .twelveDivide:
            let before = lastX
            unary(DecimalFloat.divide(x, DecimalFloat(12))?.value ?? .zero)
            lastX = before
            financial[1] = x
            financialPending = true
            lifts = false
        case .firstFlow:
            registers[0] = x
            flowCounts[0] = .one
            financial[0] = .zero
        case .nextFlow:
            let index = try flowIndex(allowing: -1) + 1
            try setFlow(index, x)
            flowCounts[index] = .one
            financial[0] = DecimalFloat(index)
        case .flowCount:
            let index = try flowIndex()
            guard x.isInteger, !x.negative, let count = x.integerMagnitude, count <= 99 else { throw CalcError(code: 6) }
            flowCounts[index] = x
        case .amortize:
            if try amortize() { overflowed = true }
        case .interest:
            try simpleInterest()
        case .netPresentValue:
            let value = try netPresentValue()
            financial[2] = value
            push(value)
        case .rateOfReturn:
            do {
                let value = try rateOfReturn()
                financial[1] = value
                push(value)
            } catch is NothingToSearch {
                financial[1] = .zero
                x = .zero
                push(.zero)
            } catch let failure as SearchFailure {
                financial[1] = failure.estimate
                push(failure.estimate)
                throw CalcError(code: 3)
            }
        case .bondPrice, .bondYield:
            try bond(yield: fn == .bondYield)
        case .straightLine, .sumOfYears, .decliningBalance:
            // Depreciation that gives an answer leaves stack lift, and a financial key left
            // ready to calculate, just as they were: straight after PV is stored, FV then
            // works out FV.
            try depreciation(fn)
            financialPending = solving
            lifts = nil
        case .date:
            try addDays()
        case .daysBetween:
            try daysBetween()
        default:
            break
        }
        if let lifts { liftEnabled = lifts }
    }

    // MARK: - Statistics

    /// The sums in R1 to R6 and the combinations of them the formulas use, worked out
    /// to thirteen digits from the ten-digit sums.
    private var sums: (n: Extended, sumX: Extended, sumY: Extended, m: Extended, nn: Extended, p: Extended) {
        let n = Extended(registers[1]), sumX = Extended(registers[2]), sumX2 = Extended(registers[3])
        let sumY = Extended(registers[4]), sumY2 = Extended(registers[5]), sumXY = Extended(registers[6])
        return (n, sumX, sumY, n * sumX2 - sumX * sumX, n * sumY2 - sumY * sumY, n * sumXY - sumX * sumY)
    }

    /// Σ+ and Σ−: adds the point in X and Y to the sums, or takes it out, and shows n.
    private mutating func accumulate(removing: Bool) throws {
        guard registerCount >= 7 else { throw CalcError(code: 6) }
        let ea = Extended(x), eb = Extended(y)
        let terms: [Extended] = [Extended(.one), ea, ea * ea, eb, eb * eb, ea * eb]
        var updated = registers
        for (offset, term) in terms.enumerated() {
            let current = Extended(registers[1 + offset])
            // A sum too large to hold is kept as the largest number, with no error.
            updated[1 + offset] = (removing ? current - term : current + term).result.value
        }
        registers = updated
        lastX = x
        x = registers[1]
    }

    /// Two results placed in X and Y, lifting the stack for each as stack lift allows.
    private mutating func pushPair(x first: DecimalFloat, y second: DecimalFloat) {
        push(second)
        liftEnabled = true
        push(first)
    }
}
