# SN-12C

A macOS recreation of the Hewlett-Packard HP-12C financial calculator, written in SwiftUI.

![The SN-12C](Screenshots/front.png)

SN-12C is an independent reimplementation, written from scratch. It contains no HP ROM,
firmware or other HP code, and it is not a product of, or affiliated with, Hewlett-Packard.

## What it does

- **Arithmetic.** RPN stack with LSTx, in true decimal arithmetic with a ten-digit mantissa
  and two-digit exponent. FIX 0 to 9 and scientific display, and the mantissa on `f` `PREFIX`.
- **Functions.** `yˣ`, `1/x`, `√x`, `eˣ`, `LN`, `FRAC`, `INTG`, `RND`, `n!`, `%`, `Δ%` and `%T`.
- **Time value of money.** `n`, `i`, `PV`, `PMT` and `FV`, each stored or solved for, with
  BEGIN and END, `12×` and `12÷`, odd periods, and the `C` compound-interest setting.
- **Loans, cash flows and bonds.** `AMORT`, `INT`, `NPV`, `IRR` with `CFo`, `CFj` and `Nj`,
  bond `PRICE` and `YTM`, and `SL`, `SOYD` and `DB` depreciation.
- **Calendar.** `DATE` and `ΔDYS` in M.DY and D.MY, with the day of the week.
- **Statistics.** `Σ+` and `Σ−` into R1 to R6, mean, weighted mean, standard deviation, the
  linear estimates and the correlation coefficient.
- **Programming.** Keystroke programs of up to 99 lines, taken from the storage registers
  seven lines at a time, with `GTO`, `x≤y`, `x=0`, `PSE`, `SST`, `BST` and the `MEM` display.
- **Continuous memory.** The calculator's state is saved between launches.

## How it is checked

HP's own HP-12C firmware is run on a processor simulator, and the same key sequences are
played into SN-12C. The displays are compared after every key. The tests in `SN12CTests`
replay recordings made that way; they hold only keys and the displays that resulted.

On randomly generated sequences, 800 or more of each kind, every display agrees for
arithmetic and functions, display formats, registers and stack, statistics, amortization,
dates, program entry and running programs.

The statistics were tried on 9,500 more sequences, made to look at every digit of every
answer and at numbers whose squares pass either end of the range, and every display
agrees. That includes a fault of the HP-12C's own: its square root goes wrong on numbers
of 1E250 and beyond, which only the correlation coefficient of enormous numbers ever
reaches, and there r comes out as 9.999999999E99 or 0 on both.

Programs and stray keys were tried on 23,000 more sequences, about 1.2 million key
presses: programs stepped and run, tests keyed by hand at every place in a program, the
last line of memory, counted loops, functions left half keyed in, each error and the
stack it leaves, answers past the largest number, and any keys at all in any order. On
the last run of them every display agrees. Along the way they found habits of the HP-12C
that SN-12C now has too: a test that fails at the keyboard skips a program line, a running
program stops on a line whose answer overflows, `12×` past the largest number is
`Error 1`, and sum-of-the-years-digits depreciation leaves a number in PMT.

These differences are known:

| Where | Difference |
|---|---|
| Bonds | About one sequence in 800: after `YTM` on a bond yielding over 100%, the price left in PV differs in its ninth digit. |
| `IRR` | When a search runs away and ends in `Error 3`, the number left in X and in i is not the firmware's. With a fraction in n, the HP-12C sometimes works `IRR` out, and SN-12C gives `Error 6`. |
| Solving for `i` | About one sequence in 800, with payments or rates far from anything real: the HP-12C settles on an enormous rate where SN-12C finds another answer or gives `Error 5`, or on a rate of almost nothing where SN-12C gives 0. |
| Declining balance | About one sequence in 1,500, with a fraction in the asset's life: the last digit differs. |
| `AMORT` and `DB` | The HP-12C works through any number of payments or years one at a time, about six payments a second. SN-12C answers at once, and stops at ten million with `Error 5`. |
| `RCL` `g` `R/S` | A function the keyboard does not show. With n at 1 or more the simulated HP-12C was still busy after what would be over an hour; SN-12C recalls nothing and carries on. |

The financial functions follow the firmware's own arithmetic rather than a textbook
formula, because the last digits depend on it: the search for `i` and for a bond's yield,
`PV`, `PMT` and `FV`, `NPV`, `IRR` and the statistics all work in its thirteen digits, in
its order. `IRR` also gives `Error 3` or `Error 7` for the same flows the firmware does:
it looks at the running total of the flows before it starts.

## Turn it over

Click the badge and the calculator flips to show the quick-reference label from the back
of the real one: worked examples for dates, simple interest, amortization, bonds and
depreciation, and where the statistics are kept.

![The back of the SN-12C, with its quick-reference label](Screenshots/back.png)

## Not done yet

- `Firmware.swift` still holds SN-15C's trigonometry, which the 12C does not use.
- The gold trim, the bracket positions and the key legends have not been compared closely
  with a photograph of a real HP-12C.

## Requirements

- macOS 15 or later
- Xcode 16 or later to build

## Building

```bash
xcodebuild -project SN12C.xcodeproj -scheme SN12C -derivedDataPath build build
```

```bash
xcodebuild -project SN12C.xcodeproj -scheme SN12C -derivedDataPath build test
```

## License

MIT or Apache 2.0, at your option. See `LICENSE-MIT` and `LICENSE-APACHE`.
