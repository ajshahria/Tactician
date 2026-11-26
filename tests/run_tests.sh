#!/bin/sh
# Runs the whole Tactician test suite. Use `make test`, which builds first.
#
#   1. tests/plain/   the manual's plain-language programs (section 5). Every
#                     compiler must accept them, so each suite runs against
#                     all three compilers.
#   2. tests/<lang>/  language-specific programs: valid/ (TAC compared),
#                     lexical/, syntax/ and semantic/ (diagnostics compared).
#                     A file whose name starts with strict_ runs with --strict.
#   3. tests/shared/  the same program in plain, C, C++ and Java style; all
#                     of them must produce the one expected TAC file
#                     (name.expected) and, when run, the one expected program
#                     output (name.output).
#   4. tests/run/     programs run with --run: printed output, or a runtime
#                     error (files named error_*, exit status 3).
#
# Set UPDATE=1 to (re)write missing expected files instead of failing.
set -u

if [ "${OS:-}" = "Windows_NT" ]; then EXE=.exe; else EXE=; fi
BUILD=build
OUT=$BUILD/test-output
mkdir -p "$OUT"

passed=0
failed=0

compiler() { echo "$BUILD/tactician-$1$EXE"; }

# check NAME EXPECTED_FILE EXPECTED_STATUS ACTUAL_STATUS ACTUAL_FILE
check() {
    c_label=$1 expected=$2 want=$3 got=$4 actual=$5
    tr -d '\r' < "$actual" > "$actual.n"
    if [ ! -f "$expected" ] && [ "${UPDATE:-0}" = 1 ]; then
        cp "$actual.n" "$expected"
        echo "NEW  $c_label (wrote $expected)"
    fi
    if [ ! -f "$expected" ]; then
        echo "FAIL $c_label: missing $expected"
        failed=$((failed + 1))
        return
    fi
    tr -d '\r' < "$expected" > "$actual.e"
    if [ "$got" -ne "$want" ]; then
        echo "FAIL $c_label: expected exit $want, got $got"
        diff -u "$actual.e" "$actual.n" | head -20
        failed=$((failed + 1))
    elif diff -u "$actual.e" "$actual.n" > "$actual.diff"; then
        echo "PASS $c_label"
        passed=$((passed + 1))
    else
        echo "FAIL $c_label: output differs"
        head -30 "$actual.diff"
        failed=$((failed + 1))
    fi
}

# run LANG OPTIONS INPUT ACTUAL [stdout-only]; sets $status
run() {
    r_lang=$1 r_options=$2 r_input=$3 r_actual=$4
    if [ "${5:-}" = stdout-only ]; then
        # shellcheck disable=SC2086
        "$(compiler "$r_lang")" $r_options "$r_input" > "$r_actual" 2>/dev/null
    else
        # shellcheck disable=SC2086
        "$(compiler "$r_lang")" $r_options "$r_input" > "$r_actual" 2>&1
    fi
    status=$?
}

# ---- 1. plain-language suites, once per compiler -----------------------------

printf '/* CRLF comment\r\n   continues */\r\nprint item;\r\n' > "$OUT/crlf_comment.tac"

for lang in c cpp java; do
    echo "== plain programs through tactician-$lang"

    for input in tests/plain/lexer/cases/*.tac "$OUT/crlf_comment.tac"; do
        name=$(basename "$input" .tac)
        want=0
        case "$name" in
            invalid_characters|operator_prefixes|unterminated_comment|unsupported_exponent) want=1 ;;
        esac
        run "$lang" --tokens "$input" "$OUT/$lang-lexer-$name" stdout-only
        check "[$lang] lexer: $name" "tests/plain/lexer/expected/$name.expected" "$want" "$status" "$OUT/$lang-lexer-$name"
    done

    for kind in valid invalid; do
        want=0; [ "$kind" = invalid ] && want=1
        for input in tests/plain/parser/$kind/*.tac; do
            name=$(basename "$input" .tac)
            run "$lang" --ast "$input" "$OUT/$lang-parser-$name"
            check "[$lang] parser $kind: $name" "tests/plain/parser/expected/$name.expected" "$want" "$status" "$OUT/$lang-parser-$name"
        done
    done

    for name in nested_scopes duplicates; do
        want=0; [ "$name" = duplicates ] && want=1
        run "$lang" --symtab "tests/plain/symbol_table/$name.tac" "$OUT/$lang-symtab-$name"
        check "[$lang] symbol table: $name" "tests/plain/symbol_table/expected/$name.expected" "$want" "$status" "$OUT/$lang-symtab-$name"
    done

    for kind in valid invalid; do
        want=0; [ "$kind" = invalid ] && want=1
        for input in tests/plain/semantic/$kind/*.tac; do
            name=$(basename "$input" .tac)
            run "$lang" --semantic "$input" "$OUT/$lang-semantic-$name"
            check "[$lang] semantic $kind: $name" "tests/plain/semantic/expected/$name.expected" "$want" "$status" "$OUT/$lang-semantic-$name"
        done
    done

    for kind in valid invalid; do
        want=0; [ "$kind" = invalid ] && want=1
        for input in tests/plain/tac/$kind/*.tac; do
            name=$(basename "$input" .tac)
            run "$lang" --tac "$input" "$OUT/$lang-tac-$name"
            check "[$lang] TAC $kind: $name" "tests/plain/tac/expected/$name.expected" "$want" "$status" "$OUT/$lang-tac-$name"
        done
    done
done

# ---- 2. language-specific suites -------------------------------------------

for lang in c cpp java; do
    echo "== $lang-style programs"
    for kind in valid lexical syntax semantic; do
        dir=tests/$lang/$kind
        [ -d "$dir" ] || continue
        want=0; [ "$kind" = valid ] || want=1
        for input in "$dir"/*.$lang; do
            [ -f "$input" ] || continue
            name=$(basename "$input" ".$lang")
            options=
            case "$name" in strict_*) options=--strict ;; esac
            run "$lang" "$options" "$input" "$OUT/$lang-$kind-$name"
            check "[$lang] $kind: $name" "$dir/$name.expected" "$want" "$status" "$OUT/$lang-$kind-$name"
        done
    done
done

# ---- 3. shared programs: one expected TAC for every style ------------------

echo "== shared programs (identical TAC from every compiler)"
for expected in tests/shared/*.expected; do
    [ -f "$expected" ] || continue
    name=$(basename "$expected" .expected)
    for lang in c cpp java; do
        run "$lang" --tac "tests/shared/$name.tac" "$OUT/shared-$name-plain-$lang"
        check "[shared] $name: plain via tactician-$lang" "$expected" 0 "$status" "$OUT/shared-$name-plain-$lang"
        run "$lang" --tac "tests/shared/$name.$lang" "$OUT/shared-$name-$lang"
        check "[shared] $name: $lang style" "$expected" 0 "$status" "$OUT/shared-$name-$lang"
    done
done

echo "== shared programs (identical output when run)"
for expected in tests/shared/*.output; do
    [ -f "$expected" ] || continue
    name=$(basename "$expected" .output)
    for lang in c cpp java; do
        run "$lang" --run "tests/shared/$name.$lang" "$OUT/shared-run-$name-$lang"
        check "[shared] $name: $lang style runs" "$expected" 0 "$status" "$OUT/shared-run-$name-$lang"
    done
done

# ---- 4. running programs ----------------------------------------------------

echo "== running programs (--run)"
for input in tests/run/*.tac; do
    [ -f "$input" ] || continue
    name=$(basename "$input" .tac)
    want=0
    case "$name" in error_*) want=3 ;; esac
    for lang in c cpp java; do
        run "$lang" --run "$input" "$OUT/run-$name-$lang"
        check "[run] $name via tactician-$lang" "tests/run/$name.expected" "$want" "$status" "$OUT/run-$name-$lang"
    done
done

echo
echo "$passed passed, $failed failed"
[ "$failed" -eq 0 ]
