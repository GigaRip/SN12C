// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// The financial functions and the calendar.
extension Calculator {
    /// A day of the Gregorian calendar and its count from a fixed day.
    struct CalendarDay: Equatable {
        var year: Int
        var month: Int
        var day: Int

        /// Days from 1 January 1970, which was a Thursday.
        var number: Int {
            let y = month <= 2 ? year - 1 : year
            let era = (y >= 0 ? y : y - 399) / 400
            let yearOfEra = y - era * 400
            let dayOfYear = (153 * (month + (month > 2 ? -3 : 9)) + 2) / 5 + day - 1
            let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
            return era * 146_097 + dayOfEra - 719_468
        }

        /// 1 for Monday to 7 for Sunday.
        var weekday: Int { ((number % 7) + 7 + 3) % 7 + 1 }

        init(year: Int, month: Int, day: Int) {
            self.year = year
            self.month = month
            self.day = day
        }

        init(number: Int) {
            let z = number + 719_468
            let era = (z >= 0 ? z : z - 146_096) / 146_097
            let dayOfEra = z - era * 146_097
            let yearOfEra = (dayOfEra - dayOfEra / 1460 + dayOfEra / 36_524 - dayOfEra / 146_096) / 365
            let dayOfYear = dayOfEra - (365 * yearOfEra + yearOfEra / 4 - yearOfEra / 100)
            let shifted = (5 * dayOfYear + 2) / 153
            day = dayOfYear - (153 * shifted + 2) / 5 + 1
            month = shifted < 10 ? shifted + 3 : shifted - 9
            year = yearOfEra + era * 400 + (month <= 2 ? 1 : 0)
        }

        static func daysIn(month: Int, year: Int) -> Int {
            switch month {
            case 2: (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
            case 4, 6, 9, 11: 30
            default: 31
            }
        }

        /// The same day of the month so many months away, or the month's last day if it has no such day.
        func adding(months: Int) -> CalendarDay {
            let total = year * 12 + (month - 1) + months
            let newYear = total / 12, newMonth = total % 12 + 1
            return CalendarDay(year: newYear, month: newMonth, day: min(day, Self.daysIn(month: newMonth, year: newYear)))
        }
    }

    /// The first and last days the calendar functions take: 15 October 1582 and 25 November 4046.
    private static let firstDay = CalendarDay(year: 1582, month: 10, day: 15).number
    private static let lastDay = CalendarDay(year: 4046, month: 11, day: 25).number

    // MARK: - The financial keys

    private func dd(_ index: Int) -> DD { financial[index].dd }

    private static func power(_ base: DD, _ exponent: DD) -> DD {
        exponent.isZero ? .one : (exponent * base.logarithm).exponential
    }

    /// n, i, PV, PMT or FV: stores X, or straight after another of them works the value out.
    mutating func financialKey(_ index: Int, solving: Bool) throws {
        endEntry()
        if solving {
            let value = try timeValue(index)
            financial[index] = value
            push(value)
        } else {
            // A number keyed next takes the place of the one just stored.
            financial[index] = x
            liftEnabled = false
        }
        financialPending = true
    }

    private func timeValue(_ unknown: Int) throws -> DecimalFloat {
        let rate = dd(1) / DD(100), pv = dd(2), pmt = dd(3), fv = dd(4)
        let growth = DD.one + rate
        if unknown != 1 {
            guard !growth.isNegative, !growth.isZero else { throw CalcError(code: 5) }
        }
        let timing = begin ? growth : DD.one
        switch unknown {
        case 0:
            var periods: DD
            if rate.isZero {
                guard !pmt.isZero else { throw CalcError(code: 5) }
                periods = (pv + fv).negated / pmt
            } else {
                let level = timing * pmt / rate
                let below = level + pv
                guard !below.isZero else { throw CalcError(code: 5) }
                let ratio = (level - fv) / below
                guard !ratio.isNegative, !ratio.isZero else { throw CalcError(code: 5) }
                periods = ratio.logarithm / growth.logarithm
            }
            guard !periods.isNegative else { throw CalcError(code: 5) }
            // n is rounded up to a whole number of periods, unless it is barely past one.
            let floor = periods.truncated
            if !((periods - floor) < DD(0.005)) { periods = floor + DD.one }
            else { periods = floor }
            return rounded(periods)
        case 1:
            let found = try periodicRate(
                periods: financial[0], present: Firmware.Number(financial[2]), payment: Firmware.Number(financial[3]),
                future: Firmware.Number(financial[4]), begin: begin, compound: compound)
            return Firmware.realResult(Firmware.Number.multiply(found, Firmware.Number(DecimalFloat(100))).roundedToTen).value
        default:
            return try amount(unknown)
        }
    }

    /// PV, PMT or FV from the other four values, in the original's own thirteen-digit
    /// steps, so that the last digit agrees.
    private func amount(_ unknown: Int) throws -> DecimalFloat {
        typealias Number = Firmware.Number
        let whole = Number(financial[0].integerPart), part = Number(financial[0].fractionalPart)
        let rate = try Number.divide(Number(financial[1]), Number(DecimalFloat(100)))
        let pv = Number(financial[2]), pmt = Number(financial[3]), fv = Number(financial[4])
        let growth = Number.add(.one, rate)
        guard !growth.isZero, !growth.negative else { throw CalcError(code: 5) }
        let log = rate.isZero ? Number.zero : try Firmware.naturalLogOnePlus(rate)
        // An odd first period earns simple interest, or compound interest with C lit.
        var odd = Number.one
        if !part.isZero {
            odd = compound ? try Firmware.exponentialOfProduct(log, part) : Number.add(.one, Number.multiply(part, rate))
        }
        if unknown == 4 {
            var power = Number.one, paid = Number.multiply(pmt, whole)
            if !rate.isZero {
                let compounded = try Firmware.exponentialOfProductAndMinusOne(log, whole)
                power = compounded.power
                paid = Number.multiply(try Number.divide(compounded.powerMinusOne, rate), pmt)
            }
            if begin { paid = Number.multiply(paid, growth) }
            let grown = Number.multiply(Number.multiply(pv, odd), power)
            return Firmware.realResult(Number.add(paid, grown).negated).value
        }
        // The annuity is kept with its sign reversed, as the original has it.
        var discount = Number.one, annuity = whole.negated
        if !rate.isZero {
            let discounted = try Firmware.exponentialOfProductAndMinusOne(log, whole.negated)
            discount = discounted.power
            annuity = try Number.divide(discounted.powerMinusOne, rate)
        }
        if begin { annuity = Number.multiply(annuity, growth) }
        let end = Number.multiply(fv, discount)
        if unknown == 2 {
            return Firmware.realResult(try Number.divide(Number.add(Number.multiply(pmt, annuity), end.negated), odd)).value
        }
        guard !annuity.isZero else { throw CalcError(code: 5) }
        return Firmware.realResult(try Number.divide(Number.add(Number.multiply(pv, odd), end), annuity)).value
    }

    /// The rate per period, as a fraction, found by the original's own search: Newton's
    /// method on the logarithm of one plus the rate, started from a rate of zero and worked
    /// in thirteen-digit steps. Following its steps is what makes the last digits agree, and
    /// the cases it gives up on.
    ///
    /// The equation is held as two sides of opposite sign, and the search is on the
    /// logarithm of their ratio. The payments always stand on the first side. What grows
    /// from the start stands on the other, unless the amount at the end is the one that
    /// opposes the payments.
    func periodicRate(
        periods: DecimalFloat, present: Firmware.Number, payment: Firmware.Number, future: Firmware.Number,
        begin: Bool, compound: Bool
    ) throws -> Firmware.Number {
        try rateSearch(periods: periods, present: present, payment: payment, future: future, begin: begin, compound: compound).rate
    }

    /// The search behind `periodicRate`, which also gives the rate the last pass started from.
    func rateSearch(
        periods: DecimalFloat, present: Firmware.Number, payment: Firmware.Number, future: Firmware.Number,
        begin: Bool, compound: Bool
    ) throws -> (rate: Firmware.Number, before: Firmware.Number) {
        typealias Number = Firmware.Number
        let failure = CalcError(code: 5)
        guard !periods.isZero, !periods.negative else { throw failure }
        let count = Number(periods), whole = Number(periods.integerPart), part = Number(periods.fractionalPart)
        let compoundOdd = !part.isZero && compound

        // The amount at the end, and what grows from the start. An odd first period at
        // simple interest splits the present value in two, one part growing a period longer.
        var atEnd = future, grown = present, longer = Number.zero
        var paymentGrows = false
        if compoundOdd {
            if begin { paymentGrows = true } else { atEnd = Number.add(future, payment) }
        } else {
            if !part.isZero {
                longer = Number.multiply(part, present)
                grown = Number.add(present, longer.negated)
            }
            if begin { grown = Number.add(grown, payment) } else { atEnd = Number.add(future, payment) }
        }
        // Money has to go both ways. The original looks only at the signs: the amount at
        // the start against the amount at the end, or against the payments if one is zero.
        let atStart = longer.isZero ? grown : longer
        if atStart.isZero || atEnd.isZero {
            let other = atStart.isZero ? atEnd : atStart
            guard !other.isZero, !payment.isZero, other.negative != payment.negative else { throw failure }
        } else if atStart.negative == atEnd.negative {
            throw failure
        }
        let endWithPayments = atEnd.isZero || payment.isZero || atEnd.negative == payment.negative

        var rate = Number.zero
        for _ in 0..<200 {
            let growth = Number.add(.one, rate)
            var power = Number.one, oddPower = Number.one
            // The payments' sum less one, and how fast that sum grows with the logarithm.
            let series: Number, slope: Number
            if rate.isZero {
                series = Number.add(whole, .minusOne)
                slope = try Number.divide(Number.multiply(whole, series), .two)
            } else {
                guard !growth.isZero, !growth.negative else { throw failure }
                let log = try Firmware.naturalLogOnePlus(rate)
                let compounded = try Firmware.exponentialOfProductAndMinusOne(log, whole)
                power = compounded.power
                let sum = try Number.divide(compounded.powerMinusOne, rate)
                series = Number.add(sum, .minusOne)
                let first = Number.multiply(Number.add(whole, .minusOne), sum)
                let second = try Number.divide(Number.add(sum, whole.negated), rate)
                slope = Number.add(first, second.negated)
                if compoundOdd { oddPower = try Firmware.exponentialOfProduct(log, part) }
            }
            let paid = Number.multiply(payment, series)
            // The odd period's growth is applied before the whole periods'.
            let first = Number.multiply(compoundOdd ? Number.multiply(grown, oddPower) : grown, power)
            let second = longer.isZero ? Number.zero : Number.multiply(Number.multiply(longer, power), growth)
            let lastPayment = paymentGrows ? Number.multiply(payment, power) : Number.zero

            // The logarithm of one side over the other, signs aside. The original divides
            // the side that is negative by the one that is positive, and the last digits
            // of the quotient depend on which way round that is.
            func log(_ side: Number, over other: Number) throws -> Number {
                guard !side.isZero, !other.isZero else { throw failure }
                if !side.negative, other.negative {
                    return try Firmware.naturalLog(Number.divide(other.magnitude, side.magnitude)).negated
                }
                return try Firmware.naturalLog(Number.divide(side.magnitude, other.magnitude))
            }

            // How fast the growing amounts grow, as a share of the side they stand on.
            func share(of side: Number) throws -> Number {
                if compoundOdd { return try Number.divide(Number.multiply(count, first), side) }
                let plain = try Number.divide(Number.multiply(whole, first), side)
                if longer.isZero { return plain }
                return Number.add(plain, try Number.divide(Number.multiply(Number.add(whole, .one), second), side))
            }

            let step: Number
            if endWithPayments {
                let paying = Number.add(Number.add(atEnd, paid), lastPayment)
                let growing = Number.add(first, second)
                guard !paying.isZero, !growing.isZero else { throw failure }
                var weight = try share(of: growing)
                if paymentGrows {
                    weight = Number.add(weight, try Number.divide(Number.multiply(whole, lastPayment), paying).negated)
                }
                weight = Number.add(weight, try Number.divide(Number.multiply(payment, slope), paying).negated)
                guard !weight.isZero else { throw failure }
                step = Number.multiply(try log(paying, over: growing), try Number.divide(.one, weight))
            } else {
                let paying = Number.add(Number.add(Number.add(paid, first), second), lastPayment)
                guard !paying.isZero else { throw failure }
                var weight = try share(of: paying)
                if paymentGrows {
                    weight = Number.add(weight, try Number.divide(Number.multiply(whole, lastPayment), paying))
                }
                weight = Number.add(try Number.divide(Number.multiply(payment, slope), paying), weight)
                guard !weight.isZero else { throw failure }
                step = Number.multiply(try log(paying, over: atEnd).negated, try Number.divide(.one, weight))
            }
            // Two sides that agree in every digit end the search where it stands.
            if step.isZero { return (rate, rate) }
            let change = Number.multiply(growth, try Firmware.exponentialAndMinusOne(step).powerMinusOne)
            let next = Number.add(rate, change)
            // The search ends when the rate, in its ten digits, has moved by less than 1e-8.
            let before = Number(negative: rate.negative, mantissa: rate.mantissa / 1000 * 1000, exponent: rate.exponent)
            let moved = Number.add(next.roundedToTen, before.negated)
            let last = rate
            rate = next
            // A rate that has fallen to minus one hundred per cent is the answer.
            if Number.add(.one, rate).isZero { return (rate, last) }
            if moved.isZero || moved.exponent < -8 { return (rate, last) }
        }
        throw failure
    }

    // MARK: - Cash flows

    /// The number in n as the index of a cash flow.
    func flowIndex(allowing lowest: Int = 0) throws -> Int {
        guard let index = financial[0].integerValue, financial[0].isInteger, index >= lowest, index <= registerCount, index <= 20 else {
            throw CalcError(code: 6)
        }
        return index
    }

    /// CF0 to CF19 are R0 to R.9, and the one after the last register there is, is FV.
    func flow(_ index: Int) throws -> DecimalFloat {
        guard index >= 0, index <= registerCount else { throw CalcError(code: 6) }
        return index < registerCount ? registers[index] : financial[4]
    }

    mutating func setFlow(_ index: Int, _ value: DecimalFloat) throws {
        guard index >= 0, index <= registerCount else { throw CalcError(code: 6) }
        if index < registerCount {
            registers[index] = value
        } else {
            financial[4] = value
        }
    }

    /// NPV, in the original's own thirteen-digit steps. It works back from the last
    /// flow, dividing by one plus the rate for each period, takes a repeated flow as an
    /// annuity, and carries the division one period past the first flow before
    /// multiplying it back.
    func netPresentValue() throws -> DecimalFloat {
        typealias Number = Firmware.Number
        let last = try flowIndex()
        let rate = try Number.divide(Number(financial[1]), Number(DecimalFloat(100)))
        let growth = Number.add(.one, rate)
        guard !growth.isZero, !growth.negative else { throw CalcError(code: 5) }
        var value = Number.zero
        for index in stride(from: last, through: 0, by: -1) {
            let amount = Number(try flow(index))
            let count = index == 0 ? 1 : flowCounts[index].integerMagnitude ?? 1
            if count == 1 {
                value = try Number.divide(Number.add(value, amount), growth)
            } else if rate.isZero {
                value = Number.add(Number.multiply(amount, Number(DecimalFloat(count))), value)
            } else if count > 1 {
                let log = try Firmware.naturalLog(growth)
                let discount = try Firmware.exponentialOfProductAndMinusOne(log, Number(DecimalFloat(count)).negated)
                let annuity = try Number.divide(discount.powerMinusOne.negated, rate)
                value = Number.add(Number.multiply(amount, annuity), Number.multiply(value, discount.power))
            }
        }
        return Firmware.realResult(Number.multiply(value, growth).roundedToTen).value
    }

    /// IRR asked of flows that are all zero.
    struct NothingToSearch: Error {}

    /// A search for IRR that started and could not finish. Error 3 then comes with the
    /// rate the search had reached in i and in X.
    struct SearchFailure: Error {
        let estimate: DecimalFloat
    }

    /// IRR. The original looks at the flows before it starts: with no change of sign
    /// among them there is no rate to find, and it gives up if their running total
    /// changes sign more than once. Its search then starts from a
    /// guess made from the totals either side of the running total's low point.
    func rateOfReturn() throws -> DecimalFloat {
        let last = try flowIndex()
        var amounts: [DD] = []
        for index in 0...last {
            let amount = try flow(index).dd
            let count = index == 0 ? 1 : flowCounts[index].integerMagnitude ?? 1
            amounts += [DD](repeating: amount, count: count)
        }
        func changes(_ values: [DD]) -> Int {
            let signs = values.filter { !$0.isZero }.map(\.isNegative)
            return zip(signs, signs.dropFirst()).filter { $0 != $1 }.count
        }
        var totals: [DD] = []
        var total = DD.zero
        for amount in amounts {
            total = total + amount
            totals.append(total)
        }
        // With nothing but zeros the answer is zero, and it takes the place of X as well.
        if amounts.allSatisfy(\.isZero) { throw NothingToSearch() }
        let flowChanges = changes(amounts)
        guard flowChanges > 0 else { throw CalcError(code: 7) }
        let totalChanges = changes(totals)
        guard totalChanges < 2 else { throw CalcError(code: 3) }
        // A running total that never changes sign leaves only a rate below zero to
        // find, and the total run from the last flow backwards is judged the same way.
        if totalChanges == 0 {
            var backwards: [DD] = []
            var sum = DD.zero
            for amount in amounts.reversed() {
                sum = sum + amount
                backwards.append(sum)
            }
            let backwardChanges = changes(backwards)
            guard backwardChanges > 0 else { throw CalcError(code: 7) }
            guard backwardChanges < 2 else { throw CalcError(code: 3) }
        }

        // The low point of the running total divides what is put in from what comes back.
        let startsNegative = amounts.first { !$0.isZero }!.isNegative
        var low = 0
        for (index, value) in totals.enumerated() where startsNegative ? value < totals[low] : totals[low] < value {
            low = index
        }

        // From here on the work is in the original's thirteen digits.
        typealias Number = Firmware.Number
        func number(_ value: Int) -> Number { Number(DecimalFloat(value)) }
        /// One plus the rate is kept to twelve digits between passes.
        func kept(_ value: Number) -> Number {
            Number(negative: value.negative, mantissa: value.mantissa / 10 * 10, exponent: value.exponent)
        }

        // The first guess: the money back over the money put in, spread over the time
        // between the middle of one and the middle of the other.
        var growth = Number.one
        var put = Number.zero, back = Number.zero, putTime = Number.zero, backTime = Number.zero
        var time = 0
        for index in 0...last {
            let amount = Number(try flow(index))
            for _ in 0..<(index == 0 ? 1 : flowCounts[index].integerMagnitude ?? 1) {
                let weighted = Number.multiply(number(time), amount)
                if time <= low {
                    put = Number.add(put, amount)
                    putTime = Number.add(putTime, weighted)
                } else {
                    back = Number.add(back, amount)
                    backTime = Number.add(backTime, weighted)
                }
                time += 1
            }
        }
        if !put.isZero, !back.isZero, put.negative != back.negative {
            let span = Number.add(try Number.divide(backTime, back), try Number.divide(putTime, put).roundedToTen.negated)
            if !span.isZero {
                let log = try Firmware.naturalLog(try Number.divide(back.magnitude, put.magnitude))
                let power = Number.multiply(log, try Number.divide(.one, span))
                growth = Number.add(.one, try Firmware.exponentialAndMinusOne(power).powerMinusOne)
            }
        }
        growth = kept(growth)

        // Newton's method on the flows' value at the time the money starts to come back.
        let turn = number(low + 1)
        /// Where the search had got to when it could go no further.
        func failure(at growth: Number) -> SearchFailure {
            let rate = Number.multiply(Number.add(growth, .minusOne), number(100)).roundedToTen
            return SearchFailure(estimate: Firmware.realResult(rate).value)
        }
        for _ in 0..<100 {
            guard !growth.isZero, !growth.negative else { throw failure(at: growth) }
            let rate = Number.add(growth, .minusOne)
            // The value of the flows and its slope, worked back from the last flow. A
            // repeated flow is taken as an annuity, and the division is carried one
            // period past the first flow.
            var value = Number.zero, slope = Number.zero
            for index in stride(from: last, through: 0, by: -1) {
                let amount = Number(try flow(index))
                let count = index == 0 ? 1 : flowCounts[index].integerMagnitude ?? 1
                if count == 1 {
                    slope = try Number.divide(Number.add(slope, value), growth)
                    value = try Number.divide(Number.add(value, amount), growth)
                } else if rate.isZero {
                    slope = Number.add(
                        Number.add(slope, Number.multiply(number(count), value)),
                        Number.multiply(amount, number(count * (count - 1) / 2)))
                    value = Number.add(value, Number.multiply(amount, number(count)))
                } else if count > 1 {
                    let log = try Firmware.naturalLog(growth)
                    let discount = try Firmware.exponentialOfProductAndMinusOne(log, number(count).negated)
                    let annuity = try Number.divide(discount.powerMinusOne.negated, rate)
                    let next = Number.add(Number.multiply(amount, annuity), Number.multiply(value, discount.power))
                    // The new value goes into the count's product as its ten stored digits.
                    let carried = Number.add(Number.multiply(number(count), next.roundedToTen), Number.multiply(slope, discount.power))
                    let shortfall = try Number.divide(Number.add(number(count), annuity.negated), rate)
                    slope = Number.add(carried, Number.multiply(amount, shortfall).negated)
                    value = next
                }
            }
            var next = growth
            var settled = true
            if !value.isZero {
                var divisor = Number.add(try Number.divide(slope, value), turn.negated)
                guard !divisor.isZero else { throw failure(at: growth) }
                // A step down never takes away more than two thirds.
                let limit = Number(negative: true, mantissa: 1_500_000_000_000, exponent: 0)
                if divisor.negative, divisor.exponent < 0 || (divisor.exponent == 0 && divisor.mantissa < limit.mantissa) {
                    divisor = limit
                }
                let step = try Number.divide(growth, divisor)
                next = Number.add(growth, step)
                // The search ends with a step too small to show in ten digits.
                settled = step.isZero || step.exponent - growth.exponent < -10
            }
            if settled {
                return Firmware.realResult(Number.multiply(Number.add(next, .minusOne), number(100)).roundedToTen).value
            }
            growth = kept(next)
        }
        throw failure(at: growth)
    }

    // MARK: - Amortization and simple interest

    /// AMORT: the interest and the principal paid over the number of payments in X.
    /// The most payments AMORT will work through. The HP-12C takes any number and works
    /// through them at about six a second, so this many would keep it busy for nineteen days.
    static let mostPayments = 10_000_000

    /// It returns whether any amount went past the largest number.
    mutating func amortize() throws -> Bool {
        guard !x.negative, x.isInteger, !x.isZero else { throw CalcError(code: 5) }
        // A rate of -100% or below is refused, as the other financial functions refuse it,
        // but only after two zeros have gone into the stack where the answers would.
        guard DecimalFloat.compare(financial[1], DecimalFloat(-100)) > 0 else {
            push(.zero)
            push(.zero)
            throw CalcError(code: 5)
        }
        guard let payments = x.integerMagnitude, payments <= Self.mostPayments else { throw CalcError(code: 5) }
        let rate = DecimalFloat.divide(financial[1], DecimalFloat(100))?.value ?? .zero
        // The payment is taken as the display shows it.
        let payment = roundedForDisplay(financial[3])
        // The balance is taken as the display shows it too.
        var remaining = roundedForDisplay(financial[2])
        var interestPaid = DecimalFloat.zero, principalPaid = DecimalFloat.zero
        var overflowed = false
        /// The value of a sum or product, noting whether it overflowed.
        func value(_ result: (value: DecimalFloat, overflow: Bool)) -> DecimalFloat {
            if result.overflow { overflowed = true }
            return result.value
        }
        for index in 0..<payments {
            // With payments at the beginning, the first one of all carries no interest.
            let free = begin && index == 0 && financial[0].isZero
            // The interest on the balance is rounded as the display shows it. What the
            // payment leaves after it is worked out first, and the balance moves by that,
            // which matters once the sums are too long for ten digits.
            let interest = free ? DecimalFloat.zero : roundedForDisplay(value(DecimalFloat.multiply(remaining, rate)))
            let principal = value(DecimalFloat.add(payment, interest))
            remaining = roundedForDisplay(value(DecimalFloat.add(remaining, principal)))
            // The interest is totalled as an amount, and shown with the payment's sign.
            interestPaid = value(DecimalFloat.add(interestPaid, interest.magnitude))
            principalPaid = value(DecimalFloat.add(principalPaid, principal))
        }
        // The sign is the payment's own, even when the payment rounds to nothing.
        if financial[3].negative { interestPaid = interestPaid.negated }
        financial[0] = DecimalFloat.add(financial[0], DecimalFloat(payments)).value
        financial[2] = remaining
        // The principal and then the interest go in as two numbers recalled would, so the
        // number of payments stays in Z unless stack lift was disabled, as after ENTER or Σ+.
        push(principalPaid)
        push(interestPaid)
        return overflowed
    }

    /// INT: simple interest on PV over n days at i a year, on a 360-day year in X and a
    /// 365-day year in Z, with the principal in Y.
    mutating func simpleInterest() throws {
        let product = (dd(0) * dd(2) * dd(1) / DD(100)).negated
        push(rounded(product / DD(365)))
        push(financial[2].negated)
        push(rounded(product / DD(360)))
    }

    // MARK: - The calendar

    /// A date keyed as M.DDYYYY, or as D.MMYYYY with D.MY lit.
    func calendarDay(_ value: DecimalFloat) throws -> CalendarDay {
        guard !value.negative, !value.isZero, value.exponent >= 0, value.exponent <= 1 else { throw CalcError(code: 8) }
        let scaled = Int(value.mantissa / UInt64(DecimalFloat.pow10(3 - value.exponent)))
        let first = scaled / 1_000_000, second = scaled / 10_000 % 100, year = scaled % 10_000
        let month = dayMonthYear ? second : first, day = dayMonthYear ? first : second
        guard month >= 1, month <= 12, day >= 1, day <= CalendarDay.daysIn(month: month, year: year) else {
            throw CalcError(code: 8)
        }
        let result = CalendarDay(year: year, month: month, day: day)
        guard result.number >= Self.firstDay, result.number <= Self.lastDay else { throw CalcError(code: 8) }
        return result
    }

    /// DATE: the date so many days from the one in Y, shown with its day of the week.
    mutating func addDays() throws {
        let start = try calendarDay(y)
        guard let days = x.integerPart.integerValue else { throw CalcError(code: 8) }
        let number = start.number + days
        guard number >= Self.firstDay, number <= Self.lastDay else { throw CalcError(code: 8) }
        let day = CalendarDay(number: number)
        let first = dayMonthYear ? day.day : day.month, second = dayMonthYear ? day.month : day.day
        let coefficient = UInt128(first * 1_000_000 + second * 10_000 + day.year)
        binary(DecimalFloat.make(negative: false, coefficient: coefficient, scale: -6).value)
        shownDate = ShownDate(first: first, second: second, year: day.year, weekday: day.weekday)
    }

    /// ΔDYS: the days from the date in Y to the date in X, and in Y the same on a 30-day month.
    mutating func daysBetween() throws {
        let from = try calendarDay(y), to = try calendarDay(x)
        let fromDay = from.day == 31 ? 30 : from.day
        let toDay = to.day == 31 && from.day >= 30 ? 30 : to.day
        let thirty = 360 * (to.year - from.year) + 30 * (to.month - from.month) + (toDay - fromDay)
        lastX = x
        x = DecimalFloat(to.number - from.number)
        y = DecimalFloat(thirty)
    }

    // MARK: - Bonds

    /// PRICE and YTM for a bond with a coupon every six months, bought on the date in Y
    /// and maturing on the date in X. PMT is the coupon rate; i is the yield, or PV the price.
    mutating func bond(yield findsYield: Bool) throws {
        let settlement = try calendarDay(y), maturity = try calendarDay(x)
        guard settlement.number < maturity.number else { throw CalcError(code: 8) }
        // Coupons fall every six months back from maturity.
        var coupons = 1
        var next = maturity
        var previous = maturity.adding(months: -6)
        while previous.number > settlement.number {
            next = previous
            coupons += 1
            previous = maturity.adding(months: -6 * coupons)
        }
        let period = DD(Double(next.number - previous.number))
        let toMaturity = DD(Double(maturity.number - settlement.number))

        // The price is worked out in the original's own thirteen-digit steps, so that
        // every digit of it agrees.
        func exactPrice(at found: Firmware.Number? = nil) throws -> (value: DecimalFloat, interest: Firmware.Number, part: DecimalFloat) {
            typealias Number = Firmware.Number
            func number(_ value: Int) -> Number { Number(DecimalFloat(value)) }
            let elapsed = try Number.divide(number(next.number - previous.number - (next.number - settlement.number)), number(next.number - previous.number)).roundedToTen
            let periods = Number.add(number(coupons), elapsed.negated).roundedToTen.decimalFloat
            let whole = Number(periods.integerPart), part = Number(periods.fractionalPart)
            // After a search for the yield, the rate found is used with all its digits.
            let rate = try found ?? Number.divide(Number(financial[1]), number(200)).roundedToTen
            let coupon = try Number.divide(Number(financial[3]), number(2))
            let growth = Number.add(.one, rate)
            guard !growth.isZero, !growth.negative else { throw CalcError(code: 5) }
            let log = try Firmware.naturalLogOnePlus(rate)
            let discount = try Firmware.exponentialOfProductAndMinusOne(log, whole.negated)
            // The coupons after the next one, as an annuity, then the next one with them.
            let annuity = rate.isZero ? whole : try Number.divide(discount.powerMinusOne.negated, rate)
            let coupons = Number.multiply(coupon, Number.multiply(annuity, growth))
            let redemption = Number.multiply(Number.add(number(100), coupon), discount.power)
            let atNextCoupon = Number.add(redemption, coupons)
            // Brought back to the settlement date, and rounded to ten digits there.
            // A lone period to run earns simple interest.
            let odd = period < toMaturity ? try Firmware.exponentialOfProduct(log, part) : Number.add(.one, Number.multiply(part, rate))
            let today = try Number.divide(atNextCoupon, odd).roundedToTen
            // On a coupon date no interest has accrued, and the coupon paid that day is not the buyer's.
            let interest = part.isZero ? Number.zero : Number.multiply(coupon, Number.add(.one, part.negated))
            let value = Number.add(today, (part.isZero ? coupon : interest).negated)
            return (Firmware.realResult(value).value, interest, periods.fractionalPart)
        }
        if !findsYield {
            let price = try exactPrice()
            financial[2] = price.value
            financial[0] = price.part
            t = y
            z = x
            y = Firmware.realResult(price.interest).value
            x = price.value
            return
        }

        // The yield comes from the same search as the i key: the coupons as payments at
        // the start of each period, the first period an odd one, and the price with its
        // accrued interest paid. The odd period earns compound interest unless it is the
        // only one, and a settlement on a coupon date has whole periods with payments at the end.
        if findsYield {
            typealias Number = Firmware.Number
            func number(_ value: Int) -> Number { Number(DecimalFloat(value)) }
            let price = Number(financial[2])
            guard !price.isZero, !price.negative else { throw CalcError(code: 5) }
            let days = next.number - previous.number
            // The part of the period gone by is rounded to ten digits, and the accrued
            // interest and the periods still to run are both reckoned from that.
            let elapsed = try Number.divide(number(days - (next.number - settlement.number)), number(days)).roundedToTen
            let periods = Number.add(number(coupons), elapsed.negated).roundedToTen.decimalFloat
            let coupon = try Number.divide(Number(financial[3]), number(2))
            let paid = Number.add(price, Number.multiply(coupon, elapsed)).roundedToTen
            let onCouponDate = periods.fractionalPart.isZero
            let search = try rateSearch(
                periods: periods, present: paid.negated, payment: coupon,
                future: onCouponDate ? number(100) : Number.add(number(100), coupon),
                begin: !onCouponDate, compound: period < toMaturity)
            let rate = search.rate
            let yield = Firmware.realResult(Number.multiply(Number.multiply(rate, number(100)).roundedToTen, .two)).value
            financial[1] = yield
            financial[0] = periods.fractionalPart
            // The price is then worked out again from the yield found, and left in PV.
            if period < toMaturity { financial[2] = try exactPrice(at: rate).value }
            push(yield)
            return
        }
    }

    // MARK: - Depreciation

    /// SL, SOYD and DB: the depreciation for the year in X, and in Y what is left to
    /// depreciate. n is the life, PV the cost, FV the salvage value and i the DB factor.
    mutating func depreciation(_ method: Fn) throws {
        let life = dd(0), cost = dd(2), salvage = dd(4), factor = dd(1)
        guard !life.isNegative, !life.isZero, !x.negative, !x.isZero, x.isInteger else { throw CalcError(code: 5) }
        // A year too large to count is long after any life there can be.
        let year = x.integerMagnitude ?? Int.max
        // Declining balance is worked out a year at a time, so it alone has a limit, the one
        // AMORT has, and only for years inside the asset's life: later ones have nothing
        // left to take.
        if method == .decliningBalance, year > Self.mostPayments, DD(Double(year - 1)) < life { throw CalcError(code: 5) }
        // A life of ten digits or more is refused.
        guard life < DD(1e10) else { throw CalcError(code: 5) }
        let whole = life.truncated, part = life - whole
        let yearsSum = (whole + DD.one) * (whole + DD(2) * part) / DD(2)
        // SOYD leaves one factor of that sum in PMT, unless the asset's life is already over.
        if method == .sumOfYears, DD(Double(year - 1)) < life { financial[3] = rounded(whole + DD(2) * part) }

        /// What is left to depreciate after so many years.
        func remaining(_ years: Int) -> DD {
            let elapsed = DD(Double(years))
            // Declining balance has nothing to take when the asset is already worth less
            // than its salvage value.
            if method == .decliningBalance, cost < salvage { return .zero }
            guard years > 0 else { return cost - salvage }
            // The last year takes whatever is left, and later years have nothing.
            guard elapsed < life else { return .zero }
            switch method {
            case .straightLine:
                return elapsed < life ? (cost - salvage) * (DD.one - elapsed / life) : .zero
            case .sumOfYears:
                guard elapsed < life else { return .zero }
                let taken = elapsed * (DD(2) * life - elapsed + DD.one) / DD(2)
                return (cost - salvage) * (DD.one - taken / yearsSum)
            default:
                var book = cost
                let keep = DD.one - factor / (DD(100) * life)
                for _ in 0..<years { book = book * keep }
                // The book value never goes below the salvage value.
                return book < salvage ? .zero : book - salvage
            }
        }

        // Each year's amount is the difference of two values rounded as the display shows them.
        let before = roundedForDisplay(rounded(remaining(year - 1)))
        let after = roundedForDisplay(rounded(remaining(year)))
        t = y
        z = x
        y = after
        x = DecimalFloat.subtract(before, after).value
    }
}
