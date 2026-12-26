# Tactician Compiler 🚀

Three compilers for one small language: **C style**, **C++ style** and **Java style**. Each has its own lexer and parser, and all three share one AST, symbol table, semantic analyzer and Three-Address Code (TAC) generator. They are built with Flex, Bison and C, and there is a browser UI.

- **Course:** Compiler Construction Lab (CSE)
- **Institution:** Metropolitan University, Bangladesh
- **Team Members:** Sadia Rahman - (232-115-092)
                    Tabassum Zaman - (232-115-098)
- **Co-Author:** Abdul Julil Shahria - (232-115-135)

## Pipeline

```text
 C source    ──► C lexer + C parser       ─┐                                          ┌─► TAC
 C++ source  ──► C++ lexer + C++ parser   ─┼─► same AST ─► symbol table ─► semantic ─┤
 Java source ──► Java lexer + Java parser ─┘                                          └─► run (output)
```

The same program written in any of the three styles, or in the manual's plain form, produces **identical TAC** and, when run, **identical output**.

| Compiler | Program wrapper | Print | Grammar |
|---|---|---|---|
| `tactician-c` | `#include <stdio.h>` + `int main() { … return 0; }` | `printf("%d\n", x);` | [grammar-c.md](docs/grammar-c.md) |
| `tactician-cpp` | `#include <iostream>` + `using namespace std;` + `int main() { … }` | `cout << x << endl;` | [grammar-cpp.md](docs/grammar-cpp.md) |
| `tactician-java` | `class Main { public static void main(String[] args) { … } }` | `System.out.println(x);` | [grammar-java.md](docs/grammar-java.md) |

All three also accept the manual's plain form (`int x; x = 5; print x;`) with no options; see [grammar.md](docs/grammar.md). Types are `int`, `float` and `bool`; Java also accepts `boolean` and `double`.

## Build

You need GCC, Flex, Bison and Make (MinGW/MSYS on Windows).

```sh
make          # build/tactician-c, build/tactician-cpp, build/tactician-java
make test     # build and run the whole test suite
make clean
```

## Usage

```text
tactician-<lang> [--tokens | --ast | --symtab | --semantic | --tac | --run | --all] [--strict] source-file
```

| Option | Output |
|---|---|
| `--tokens` | token stream, with line:column |
| `--ast` | abstract syntax tree |
| `--symtab` | scoped symbol table |
| `--semantic` | semantic analysis result |
| `--tac` | three-address code (the default) |
| `--run` | run the program and print its output |
| `--all` | every phase above, one section each |
| `--strict` | require the language's `main`/class wrapper |

Exit status: `0` success, `1` lexical/syntax/semantic errors (no TAC is produced), `2` usage or file errors, `3` the program compiled but failed while running (for example, division by zero). Diagnostics go to stderr.

```sh
build/tactician-c    --tac tests/shared/countdown.c
build/tactician-cpp  --tac tests/shared/countdown.cpp
build/tactician-java --tac tests/shared/countdown.java
```

All three print:

```text
n = 5
total = 0
L1:
if n > 0 goto L2
goto L3
L2:
t1 = total + n
total = t1
t2 = n - 1
n = t2
goto L1
L3:
print total
```

Running a program (`--run`):

```text
$ build/tactician-java --run tests/shared/countdown.java
15

$ build/tactician-c --run examples/c/error_runtime.c
12
Runtime error at line 9: division by zero.
```

Error examples:

```text
$ build/tactician-c examples/c/error_syntax.c
5:5 near 'printf': syntax error, unexpected printf, expecting ;

$ build/tactician-cpp tests/cpp/syntax/missing_iostream.cpp
3:5: cout requires #include <iostream>

$ build/tactician-java examples/java/error_semantic.java
Semantic error at line 6: Operator '+' requires numeric operands, but found bool and int.
```

## Web UI

```sh
make
python server/server.py      # then open http://localhost:8000
```

The page has a code editor with a C / C++ / Java switch, Open and Save buttons, a Strict option and an Examples menu (valid and error programs for each language). Output tabs show **Tokens · AST · Symbol Table · Semantic · TAC · Output · Errors**. **Output** shows what the program prints when it runs, or the runtime error that stopped it. Clicking an error jumps to its line. `Ctrl+Enter` compiles. A light/dark theme toggle is included.

The server uses only the Python standard library. Its API is `POST /api/compile` with `{language, source, phase, strict}`, and it returns `{output, errors, exitCode}`.

### Deploying on Render

The repository includes a `Dockerfile` and a Render Blueprint (`render.yaml`). The Docker build compiles the three compilers and runs the whole test suite, so a deploy only goes live if every test passes. In the Render dashboard choose **New → Blueprint**, pick this repository, and apply it. Render then builds the image and serves the web UI on `$PORT`, and redeploys on every push to `main`.

## Project layout

```text
src/
├── core/            shared: ast/, symbol_table/, semantic/, tac/, interpreter/, common/
├── frontend/        shared front-end plumbing: tokens, lexer helpers, lexer→Bison adapter
├── lang/
│   ├── c/           lexer.l  parser.y
│   ├── cpp/         lexer.l  parser.y
│   └── java/        lexer.l  parser.y
└── main.c           the one driver linked into all three compilers
tests/
├── plain/           the manual's plain-form suites, run against all three compilers
├── c/ cpp/ java/    valid/ lexical/ syntax/ semantic/ per language
├── shared/          one program in plain/C/C++/Java style + one expected TAC and output
├── run/             programs run with --run, including runtime errors
├── unit/            symbol-table and TAC unit tests
└── run_tests.sh
examples/            c/ cpp/ java/ programs for the web UI
server/  frontend/   the web UI
docs/                grammars, design notes, decisions, report
```

## Tests

`make test` runs:

- the original lexer, parser, symbol-table, semantic and TAC suites (66 cases) **against each of the three compilers**
- valid and error programs for each language style, including `--strict`
- the shared programs: every style must produce the same expected TAC and the same output
- programs run with `--run`, including each runtime error, through all three compilers
- two unit-test programs (symbol-table API, TAC determinism)

Current result: **296 passed, 0 failed**, plus both unit tests.

## Documentation

- [docs/grammar.md](docs/grammar.md): the plain grammar, precedence and typing rules
- [docs/grammar-c.md](docs/grammar-c.md), [docs/grammar-cpp.md](docs/grammar-cpp.md), [docs/grammar-java.md](docs/grammar-java.md): the language layers
- [docs/decisions.md](docs/decisions.md): project decisions
- [docs/report.md](docs/report.md): project report
- Design notes: [lexer](docs/lexer-design.md), [parser](docs/parser-design.md), [symbol table](docs/symbol-table-design.md), [semantic](docs/semantic-design.md), [TAC](docs/tac-design.md), [program runner](docs/interpreter-design.md)
