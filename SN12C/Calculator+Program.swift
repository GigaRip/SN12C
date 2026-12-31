// -----------------------------------------------------------------------------
// Copyright © 2026 GigaRip LLC.
//
// Licensed under the MIT License or the Apache License, Version 2.0, at your
// option. See LICENSE-MIT and LICENSE-APACHE in the repository root.
//
// SPDX-License-Identifier: MIT OR Apache-2.0
// -----------------------------------------------------------------------------

import Foundation

/// Keystroke programming: memory, editing, and execution.
extension Calculator {
    // MARK: - Program mode: keying in and editing

    /// Records an instruction, or carries out one of the functions that edit the program.
    mutating func programEntry(_ op: Op) -> Bool {
        switch op {
        case .programMode:
            // Leaving Program mode goes back to line 00.
            programMode = false
            pc = 0
        case .sst:
            pc = pc >= program.count ? 0 : pc + 1
        case .bst:
            pc = pc == 0 ? program.count : pc - 1
        case .gotoLine(let line):
            guard line <= program.count else {
                error = 4
                return true
            }
            pc = line
        case .clearProgram:
            program = [Op](repeating: .gto(0), count: Self.initialLines)
            pc = 0
        case .clearPrefix:
            break
        case .memory:
            transient = .text(memoryText)
        case .compound:
            compound.toggle()
        case .fn(.dayMonthYear):
            dayMonthYear = true
        case .fn(.monthDayYear):
            dayMonthYear = false
        case .fn(.clearRegisters):
            // CLEAR REG does nothing in Program mode, and is not a line either.
            break
        case .sto(let register, .some) where register > 4:
            // Storage arithmetic on a register that cannot take it is refused as it is keyed.
            error = 4
        default:
            if pc >= program.count {
                // The next seven lines take the highest storage register there still is.
                guard program.count < Self.maximumLines else {
                    error = 4
                    return true
                }
                registers[registerCount - 1] = .zero
                program += [Op](repeating: .gto(0), count: Self.linesPerRegister)
            }
            pc += 1
            program[pc - 1] = op
        }
        return true
    }

    // MARK: - Running

    /// Runs the program until it stops, for the tools that play key sequences.
    mutating func run(maxSteps: Int = 5_000_000) {
        var steps = 0
        while running, steps < maxSteps {
            step()
            steps += 1
        }
    }

    /// Executes the next line.
    mutating func step() {
        pausing = false
        let line = nextLine
        guard line <= program.count else {
            pc = 0
            running = false
            return
        }
        pc = line + 1
        do {
            switch program[line - 1] {
            case .gto(let target):
                financialPending = false
                endEntry()
                // A running program sent to the line after the last one has reached the
                // end of memory. Any other line that is not there is an error.
                guard target <= program.count || (running && target == program.count + 1) else {
                    throw CalcError(code: 4)
                }
                pc = target
                // GTO 00 is how a program ends.
                if target == 0 { running = false }
            case .fn(.runStop):
                financialPending = false
                endEntry()
                running = false
            default:
                // A running program stops on a line whose answer is past the largest number,
                // with that number on the display.
                if try perform(program[line - 1], inProgram: true), running {
                    pc = line
                    running = false
                }
            }
        } catch let failure as CalcError {
            error = failure.code
        } catch {}
        if error != nil {
            // A running program stops on the line that failed. A line stepped by hand is passed.
            if running { pc = line }
            running = false
            entering = false
        }
        // Past the last line is the top of memory, where a program stops.
        if pc > program.count {
            // A program that runs off the end stops with its number finished. A line
            // stepped by hand leaves a number open.
            if running { endEntry() }
            pc = 0
            running = false
        }
    }

    /// Passes over the next line, as a conditional test that fails does. Skipping from
    /// the last line passes over line 00, where a program would stop, and goes on at 01.
    mutating func skipLine() {
        pc = pc == program.count + 1 ? 1 : pc + 1
    }

    /// A test that fails when keyed in Run mode passes over a line too: the program moves
    /// on by one, from the last line to line 00 and from line 00 to line 01.
    mutating func skipLineFromKeyboard() {
        pc = pc >= program.count ? 0 : pc + 1
    }

    // MARK: - Program lines

    /// A line as Program mode shows it: its number, a dash and its keycodes.
    func lineCells(_ line: Int) -> [LCD.Cell] {
        var cells = [LCD.Cell](repeating: LCD.Cell(), count: LCD.cellCount)
        for (index, character) in (DecimalFloat.padded(UInt64(line), to: 2) + "-").enumerated() {
            cells[index + 1].char = character
        }
        guard line > 0, line <= program.count else { return cells }
        let codes = program[line - 1].codes
        guard let first = codes.first else { return cells }
        var text = codes.joined(separator: " ")
        var commaAt: Int?
        if text.count > 7 {
            // Three two-digit codes have no room for both blanks: a comma joins the first two.
            text = first + codes.dropFirst().joined(separator: " ")
            commaAt = LCD.cellCount - text.count + first.count - 1
        }
        for (offset, character) in text.enumerated() {
            cells[LCD.cellCount - text.count + offset].char = character
        }
        if let commaAt { cells[commaAt].comma = true }
        return cells
    }
}
