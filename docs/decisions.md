# Finalized Language Decisions

The Compiler Construction Lab Manual remains authoritative for required project features. This log records approved choices for details the manual does not specify. The matching formal grammar and semantic compatibility table are maintained in [grammar.md](grammar.md).

## Compiler architecture

- Maintain three source-language front ends: C-style, C++-style, and Java-style.
- Each front end has its own lexer and parser and converts its input into the shared AST.
- Share the AST, symbol table, semantic analyzer, and TAC generator across all three front ends.
- Build separate compiler executables for C, C++, and Java source-language inputs.
- Preserve the original Tactician mini-language syntax as a supported input format.
- Provide a browser-based interface for writing and running programs; the web interface replaces the previous Java Swing GUI.
- Keep the existing C compiler implementation stable while introducing the additional front ends incrementally.

## Front-end decisions

These record how the three front ends were built on the shared core.

- **Layout.** The unchanged core lives in `src/core/` (AST, symbol table, semantic analysis, TAC, source locations). Front-end plumbing shared by all languages lives in `src/frontend/` (token type, lexer position helpers, lexer-to-Bison adapter, parser interface). Each language has only `src/lang/<language>/lexer.l` and `parser.y`.
- **One driver.** `src/main.c` is linked into all three compilers. It selects a phase with `--tokens`, `--ast`, `--symtab`, `--semantic`, `--tac` (the default) or `--all`.
- **Plain form everywhere.** Every compiler accepts the manual's plain statement list with no options, so the manual's required syntax works in all three. The language-specific syntax is an extra layer on top.
- **Same AST.** `printf(...)`, `cout << ...` and `System.out.println(...)` build the existing `Print` node. The statements inside `main`/the class become the program's statement list (no extra block or scope). The same program in any style therefore produces identical symbol tables and TAC. `tests/shared/` checks this.
- **Wrapper checks are syntax-phase errors.** Examples are a missing `#include <stdio.h>` for `printf`, a missing `#include <iostream>` or `using namespace std;` for `cout`, and a wrongly named Java `main` method. They are reported with a line and column and stop compilation before semantic analysis, like other syntax errors.
- **`--strict`** makes the wrapper (`int main()` or the Java class) mandatory, in all three compilers.
- **`main` is a keyword in the C and C++ front ends**, as in those languages. This also keeps the plain-form syntax messages identical across the three compilers. Without it, `int x` followed by a missing `;` would report "expecting ( or ;".
- **One value per print.** `printf` takes one format string with exactly one conversion and one value. `cout` takes one value, optionally followed by `endl` or `"\n"`. This matches the manual's `print expression;`.
- **Java type names.** `boolean` and `double` are accepted as `bool` and `float`.
- **Running programs.** `--run` and the web UI's Output tab execute the checked AST in the shared core (`src/core/interpreter/`), not the TAC text, because TAC has no types. Runtime errors (division by zero, unassigned variable, integer overflow, more than 1,000,000 steps) exit with status 3. Booleans print as `true`/`false` and floats keep a decimal point, in every language style.
- **Generated code stays out of `src/`.** Flex and Bison output goes to `build/<language>/`. `.gitignore` ignores `build/`.

## Language details

- Support both `//` single-line comments and `/* ... */` block comments; the lexer discards them.
- Support logical NOT (`!`). Unary minus is excluded at this stage.
- Use conventional precedence: `!`, `* / %`, `+ -`, relational, equality, `&&`, `||` (highest to lowest).
- Binary arithmetic and logical operators are left-associative. Relational and equality operators do not chain.
- Integer literals contain digits; floating-point literals use digits-dot-digits. Scientific notation is unsupported.
- Permit one variable per declaration; declaration initialization is unsupported.
- Permit empty programs, empty blocks, and nested blocks.
- Integer division produces `int`.
- Mixed `int`/`float` arithmetic and equality are supported through promotion to `float`.
- Boolean equality (`==`, `!=`) is supported.
- `if` and `while` conditions must evaluate to `bool`.
- Modulo accepts integer operands only.
- Assignment permits widening from `int` to `float`; narrowing from `float` to `int` is rejected.

These language decisions supplement the manual where its specification leaves exact behavior open. They do not add features such as arrays, functions, declaration initialization, or unary minus.

## Compiler phase behavior

- Preserve source locations for useful diagnostics.
- Do not generate TAC if lexical, syntax, or semantic errors occur.
- Keep the Google Sheets prompt log separate from repository project documentation.
