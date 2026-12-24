# SAFE language compiler

This repository contains the SAFE language specification and its x86-64 NASM compiler bootstrap.

## Current target

- Compiler implementation: x86-64 Assembly, written in NASM.
- Initial executable format: Linux ELF64.
- Linker: GNU `ld`, using direct Linux system calls (no C runtime).
- Windows PE support is a later milestone.

## Build

Requirements: NASM and GNU binutils (`ld`).

```sh
make
```

The executable is created at `build/safe`.

## Lexer

The first working frontend milestone is a token-dump mode:

```sh
build/safe --tokens tests/lexer.safe
```

Each output line contains a token type, a tab, and the exact source bytes for that token. Newlines are emitted as `NEWLINE` tokens with a visible `\\n` spelling. The lexer recognizes the current reserved words, ASCII identifiers, decimal integer literals, quoted strings, the language's currently listed punctuation, and common one- and two-character operators.

The bootstrap lexer currently has these deliberate limits:

- Source files are limited to less than 1 MiB.
- Identifiers are ASCII letters/underscore followed by ASCII letters, digits, or underscore.
- Quoted strings are scanned as raw bytes; escape-sequence rules are not defined yet.
- Unterminated strings and unrecognized bytes produce error tokens and a nonzero exit status.
- This is a lexer only: it does not yet parse or compile SAFE programs.

Run the test suite with:

```sh
make test
```

## Project layout

- `LANGUAGE_SPEC.md` — canonical language specification and unresolved design questions.
- `src/main.asm` — NASM entry point.
- `src/lexer.asm` — file reader, token scanner, and token output.
- `Makefile` — ELF64 build and test commands.
- `tests/` — lexer fixtures and checks.

## Development status

The lexer is the first compiler component. The next milestone is a parser built on its token stream; semantic analysis and code generation follow only after their language rules are sufficiently specified.
