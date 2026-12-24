# SAFE language compiler

This repository contains the SAFE language specification and the first implementation scaffold for its compiler.

## Current target

- Compiler implementation: x86-64 Assembly, written in NASM.
- Initial executable format: Linux ELF64.
- Initial build model: NASM object file linked directly with `ld`; no C runtime is required by the bootstrap executable.
- Windows PE support is a later milestone.

## Build

Requirements: NASM and GNU binutils (`ld`).

```sh
make
```

The executable is created at `build/safe`.

Run it without arguments to see its current command-line usage. The compiler frontend is not implemented yet; the next implementation milestone is the source-file reader and lexer.

## Project layout

- `LANGUAGE_SPEC.md` — canonical language specification and unresolved design questions.
- `src/main.asm` — NASM executable entry point / CLI bootstrap.
- `Makefile` — reproducible ELF64 build.
- `tests/` — source-language fixtures for future compiler tests.

## Development status

This is an early bootstrap, not a functioning language compiler yet. Features are added only after their semantics are specified and tested.
