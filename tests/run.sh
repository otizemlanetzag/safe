#!/bin/sh
set -eu

COMPILER="${1:-./build/safe}"
OUTPUT="$(mktemp)"
trap 'rm -f "$OUTPUT"' EXIT

"$COMPILER" --tokens tests/lexer.safe > "$OUTPUT"

check_token() {
    if ! grep -F "$(printf '%s\t%s' "$1" "$2")" "$OUTPUT" >/dev/null; then
        echo "Missing token: $1 $2" >&2
        cat "$OUTPUT" >&2
        exit 1
    fi
}

check_token KW_VAR var
check_token IDENTIFIER count
check_token EQUAL =
check_token INTEGER 12
check_token KW_IF if
check_token KW_ELSE else
check_token KW_WHILE while
check_token KW_FOR for
check_token KW_IN in
check_token KW_PERMANENT permanent
check_token KW_GARBAGE garbage
check_token KW_COMPILE compile
check_token GREATER_EQUAL '>='
check_token BACKSLASH '\'
check_token PLUS_EQUAL '+='
check_token KW_NEXT next
check_token STRING '"lexer fixture"'

if ! grep -F "$(printf 'EOF\t')" "$OUTPUT" >/dev/null; then
    echo "Missing EOF token" >&2
    cat "$OUTPUT" >&2
    exit 1
fi

echo "Lexer smoke tests passed."
