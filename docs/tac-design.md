# TAC Generator Design

## Purpose

Three-Address Code (TAC) is an intermediate representation between the source
language and a later target-code stage. Each instruction is kept small, usually
with one operation and at most two operands. Tactician prints this IR for
inspection; this module does not generate assembly or executable files.

## Interface and validation

`tac_generate(const AstProgram *, FILE *)` in `src/core/tac/tac.h` walks an AST and
writes TAC to the supplied stream. It does not change the AST. The caller must
first validate the program. The command-line driver parses the source, runs
`semantic_analyze`, and only then calls `tac_generate`. A semantic failure
returns before TAC output is opened, so invalid programs cannot produce partial
TAC.

## Values and temporaries

Integers are printed as decimal digits and Booleans as `true` or `false`.
Floating values always keep a decimal point (`2.0`, `2.5`). Without it,
`x / 2.0` would print as `x / 2` and read like integer division. Declarations
have no TAC instruction because this project has no runtime storage backend.
Assignments and print statements keep their source order.

## Variable names and shadowing

TAC has one flat namespace, while Tactician blocks have nested scopes. A
variable normally keeps its source name. When a declaration shadows a variable
of an enclosing scope, the inner variable gets its own TAC name, `name.N`, where
N counts the shadowing declarations of that name. A dot cannot appear in a
source identifier, so these names never collide with user variables.
Uses resolve to the innermost declaration visible at that point in the source.
A use before the inner declaration still refers to the outer variable, which
matches semantic analysis.

```text
int x;  x = 1;          x = 1
{                       
    float x;  x = 2.5;  x.1 = 2.5
    print x;            print x.1
}
print x;                print x
```

Every computed arithmetic or Boolean result receives a temporary (`t1`, `t2`,
...). A fresh generator context starts numbering at `t1` for every call. For
example, `c = a + b * 2;` emits `t1 = b * 2`, `t2 = a + t1`, then `c = t2`.

## Expressions and short-circuit logic

Arithmetic operators emit one operation per temporary. Relational and equality
expressions produce a Boolean temporary initialized to `false`; branches set it
to `true` when the comparison succeeds. Boolean values use the textual literals
`true` and `false`.

`&&` and `||` are translated using conditional branches. The right operand of
`&&` is reached only when the left operand is true; the right operand of `||`
is reached only when the left operand is false. `!` swaps the true and false
destinations when used as a condition, and emits a Boolean operation when its
value must be stored.

## Control flow

Labels (`L1`, `L2`, ...) and temporaries are counted independently in one
per-generation context. If statements branch around their selected blocks; an
if-else also jumps over the else branch after the then branch. A while loop
places its condition at a test label, branches to its body or exit label, and
jumps back to the test label after the body. Nested blocks are traversed in
source order and do not add runtime instructions; they only open a naming scope
(see above).

## Build and tests

Build the compilers with `make`, then run one on a source file:

```text
make
build/tactician-c.exe --tac path/to/program.tac
```

`make test` runs lexer, parser, symbol-table, semantic, and TAC tests. TAC tests compare exact output for valid programs and verify
semantic diagnostics plus an empty TAC output for invalid programs.

## Limitations

TAC is a readable textual IR, not executable code. It has no storage layout,
runtime, register allocation, optimization, or machine-code backend. Floating
literals use up to 15 significant digits (`%.15g`, with `.0` added to whole
numbers), so the text is intended for readable intermediate output rather than
round-trip source serialization.
