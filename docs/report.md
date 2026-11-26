# Project Report

## 9. Lexer Design

The lexer is implemented using Flex and C. It scans the input stream and returns tokens through the shared `Token` structure, which records token kind, source lexeme, one-based line and column, and converted numeric values where relevant. The scanner API is `lexer_set_input(FILE *)` followed by repeated calls to `lexer_next(Token *)` until `TOKEN_EOF`.

Explicit rules recognize the approved keywords and Boolean literals before the generic identifier rule. Flex's longest-match behavior distinguishes multi-character operators such as `==`, `!=`, `<=`, `>=`, `&&`, and `||` from their one-character forms. Identifiers use `[A-Za-z_][A-Za-z0-9_]*`; integers use `[0-9]+`; floats use `[0-9]+\.[0-9]+`. Scientific notation is reported as unsupported.

Whitespace, `//` comments, and `/* ... */` comments are discarded. A Flex start condition reads block comments and reports an unterminated comment at its opening location. The location tracker counts LF, CR, and CRLF correctly and retains token start positions. Invalid characters produce location-bearing lexical errors; scanning continues, and the standalone driver returns a nonzero status if any error was found.

The lexer was built from a clean build directory with GCC and Flex. Running `make test` executed eight focused cases; all eight passed. The test cases are under `tests/plain/lexer/cases/`, with their expected output under `tests/plain/lexer/expected/`.

## 10. Parser Design

The syntax analyzer is implemented in `src/lang/c/parser.y` with Bison. The parser grammar follows the approved statement and expression productions. Expression precedence is represented by separate grammar levels from `logical_or` down to `primary`, which gives `!` the tightest binding, followed by multiplicative, additive, relational, equality, `&&`, and `||`. Binary arithmetic and logical rules are left-recursive for left associativity. Relational and equality rules allow at most one comparison operator at their respective level, so chained comparisons are rejected.

`src/frontend/lexer_adapter.c` maps the existing Flex `TokenKind` values to Bison tokens, transfers identifier and numeric values, and provides token source locations. Bison verbose errors are combined with the current lexeme and line/column. The parser has recovery points at semicolons and closing braces; any lexical or syntax error causes `parser_parse` to return failure without an AST.

The parser was built with the installed Bison 2.4.2 and GCC 6.3.0. The integrated `make test` run passed all eight lexer cases and all fourteen parser cases, including operator precedence, nested/control-flow statements, empty input, malformed syntax, lexical errors, recovery at a closing brace, and rejected comparison chains.

## 11. Abstract Syntax Tree

The AST is defined in `src/core/ast/ast.h` and constructed through functions in `src/core/ast/ast.c` during Bison reductions. `AstProgram` owns a statement list. Tagged `AstStmt` nodes represent declarations, assignments, blocks, conditionals, loops, and print statements. Tagged `AstExpr` nodes represent identifiers, integer/float/Boolean literals, binary operators, and unary logical NOT. Nodes preserve one-based source start locations. Parentheses affect expression grouping but do not create AST nodes.

The `ast_print` function displays an indented tree. For example, `age = 21 + 5;` appears as an assignment whose value is a `Binary (+)` node with integer children `21` and `5`. AST free functions recursively release child nodes, statement-list cells, and owned identifier strings. Bison destructors release semantic values discarded during error recovery; a parse containing any error does not return its AST to the caller.

## 12. Semantic Analysis

The semantic analyzer in `src/core/semantic/` walks the parsed AST in source order using a fresh symbol table. Declarations become visible when their declaration nodes are visited, so an earlier assignment or expression use cannot see a later declaration. Each block enters a scope and restores its parent scope when traversal leaves the block; this includes blocks used by `if`, `if-else`, and `while`. Child-scope shadowing is preserved, and duplicate declarations in one scope are reported.

Expression analysis recursively returns `int`, `float`, `bool`, or an internal error type. It enforces numeric arithmetic, integer-only modulo, numeric relational comparisons, compatible equality, Boolean logical operators and NOT, approved assignment widening, and Boolean control-flow conditions. `print` accepts any correctly typed expression. Errors include source lines; analysis continues across independent statements and suppresses type follow-ons when an operand is already invalid.

The public `semantic_analyze` API returns a success flag and error count and writes diagnostics to a caller-provided stream. The semantic command-line driver first requires successful parsing, then runs semantic analysis. A clean integrated test run passed all eight lexer cases, fourteen parser cases, three symbol-table harness cases, and twenty-four semantic cases (six valid and eighteen invalid), with no failures.

## 13. Symbol Table

The symbol table in `src/core/symbol_table/` stores each declared name, its `int`, `float`, or `bool` type, scope ID, and declaration line. Scopes form a retained parent/child tree with the program's outer scope at ID 0. Lookup starts at the current scope and walks outward; local lookup checks only the current scope. A declaration is rejected as a duplicate only if its name already exists in the current scope.

The project permits shadowing: a nested scope may declare a name already present in a parent. The nested declaration is found while that scope is active; after exiting, lookup resolves the parent declaration again. Blocks in the AST create scopes, including nested blocks and the blocks used as `if` and `while` bodies. Exited scopes stay in the tree for table display, but ordinary lookup does not search exited siblings or descendants.

`symbol_table_build_from_ast` traverses declarations and block statements, reports duplicates with line and scope, and provides a readable scope-tree dump. The table retains a borrowed association between AST blocks and their built scopes; a later AST walk can re-enter a matching block with `symbol_table_enter_existing_block`. The build helper gathers declarations before semantic analysis and therefore does not enforce declaration-before-use. The next semantic pass should populate a fresh table in source order as it visits declarations and expressions.

The integrated `make test` run passed eight lexer cases, fourteen parser cases, and all three symbol-table harness cases (the API unit checks and two AST-based table snapshots). The tests cover all three types, lookup and missing names, same-scope duplicates, nested shadowing, parent visibility, scope exit/restoration, AST scope creation for blocks/conditionals/loops, and readable table output.

## 14. Intermediate Code

The TAC generator in `src/core/tac/` translates a semantically valid AST into readable Three-Address Code. Declarations have no runtime instruction in this project. Assignments and print statements emit instructions in source order; arithmetic operations use numbered temporary values. Relational and equality expressions are materialized as `true` or `false` temporaries. Logical AND and OR use conditional jumps to preserve short-circuit evaluation.

If and if-else statements use labels and conditional jumps to select the correct branch. A while loop places its condition at a test label and jumps back to that label after each body execution. Temporary and label counters restart for each generation call. A declaration that shadows an outer variable gets its own TAC name (`count.1`), so inner and outer variables stay distinct in the flat TAC namespace. Float literals keep their decimal point (`2.0`). The CLI runs parsing and semantic analysis before generation, and produces no TAC when semantic analysis fails.

The integrated verification run passed eight lexer cases, fourteen parser cases, three symbol-table cases, and twenty-four semantic cases. The TAC suite passed six exact-output valid programs and seven invalid semantic programs that produced diagnostics without TAC; a separate unit check confirmed deterministic output and counter reset across repeated calls. The build completed with the project's installed GCC 6.3.0, Flex 2.5.35, Bison 2.4.2, and Make 3.81.

## 15. Three Front Ends on a Shared Core

The project builds three compilers: `tactician-c`, `tactician-cpp` and `tactician-java`. Each has its own Flex lexer and Bison parser in `src/lang/<language>/`. All three build the same AST, so the symbol table, semantic analyzer and TAC generator in `src/core/` are shared and were not changed. Every compiler still accepts the manual's plain statement-list form. On top of it, each adds the program wrapper and print statement of its language: `#include <stdio.h>`, `int main()` and `printf` for C; `#include <iostream>`, `using namespace std;` and `cout << x << endl` for C++; and a class with `public static void main(String[] args)` and `System.out.println` for Java. The language-specific print statements build the existing `Print` node. The statements inside `main` or the class become the program's statement list. As a result, the same program written in any style produces byte-identical three-address code.

Shared front-end code lives in `src/frontend/`. `lexer_support.c` tracks positions and builds tokens for all three lexers. `lexer_adapter.c` connects the shared token stream to whichever Bison parser it is compiled with; each parser provides its own token mapping through `parser_token_code`. One driver, `src/main.c`, is linked into all three compilers and chooses the phase to print with `--tokens`, `--ast`, `--symtab`, `--semantic`, `--tac` (the default) or `--all`. `--strict` makes the language wrapper mandatory. The Makefile compiles the core once and links it three times, once with each language's generated parser and lexer. Because these are separate programs, the generated `yyparse` and `yylex` names never clash.

The per-language grammars are documented in `docs/grammar-c.md`, `docs/grammar-cpp.md` and `docs/grammar-java.md`.

## 16. Web Interface

`server/server.py` is a small server that uses only the Python standard library. It serves the page in `frontend/` and provides `POST /api/compile`, which takes `{language, source, phase, strict}`. The server writes the source to a temporary file, runs the matching compiler with a five-second timeout and returns `{output, errors, exitCode}`. The page has a code editor with line numbers, a C / C++ / Java switch, Open and Save buttons, a Strict option and an Examples menu (valid and error programs for each language from `examples/`). Output tabs show Tokens, AST, Symbol Table, Semantic, TAC and Output (what the program prints when run), and an Errors tab lists diagnostics that jump to their source line when clicked.

## 17. Running Programs

`--run` executes a compiled program and prints its output. The runner is in the shared core (`src/core/interpreter/`), so all three compilers behave the same. It walks the checked AST rather than the TAC text, because TAC carries no types and integer and float division would be indistinguishable. Integer `/` and `%` truncate toward zero, `int` values widen to `float`, and `&&`/`||` short-circuit. Division or modulo by zero, reading a variable that was never assigned, 64-bit integer overflow, and running more than one million steps (an endless loop) are runtime errors. They stop the program with the source line and exit status 3. See `docs/interpreter-design.md`.

## 18. Test Results

`make test` builds the three compilers and two unit-test programs, then runs `tests/run_tests.sh`:

- The original plain-language suites (lexer, parser, symbol table, semantic, TAC) in `tests/plain/` run against **each** of the three compilers. All 66 cases pass for each compiler.
- Language-specific suites in `tests/c/`, `tests/cpp/` and `tests/java/` cover valid programs and lexical, syntax and semantic errors for each style, including `--strict`.
- `tests/shared/` holds three programs written in plain, C, C++ and Java style. Every version, compiled by every compiler that accepts it, must match one expected TAC file, and when run must print one expected output.
- `tests/run/` holds programs run with `--run`, covering arithmetic, short-circuiting, loops and each runtime error, through all three compilers.

The latest run passed all 296 checks (plus the two unit-test programs) with GCC 6.3.0, Flex 2.5.35, Bison 2.4.2 and GNU Make 3.81.
