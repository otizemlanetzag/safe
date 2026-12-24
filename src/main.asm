; SAFE compiler bootstrap
; Target: Linux x86-64, ELF64
; Assembler: NASM
; This is only the executable/CLI foundation. It does not parse or compile SAFE yet.

BITS 64
DEFAULT REL

SECTION .rodata
usage_msg: db "SAFE compiler (bootstrap)", 10
           db "Usage: safe <source-file>", 10
           db "The compiler frontend is not implemented yet.", 10
usage_len: equ $ - usage_msg

SECTION .text
GLOBAL _start

_start:
    ; At process entry, [rsp] contains argc.
    mov rax, [rsp]
    cmp rax, 2
    jl .show_usage

    ; A source path was supplied. Until the lexer exists, fail explicitly
    ; rather than pretending that compilation succeeded.
    mov rdi, 2
    mov rsi, not_ready_msg
    mov rdx, not_ready_len
    call write_all
    mov rdi, 1
    jmp exit_process

.show_usage:
    mov rdi, 1
    mov rsi, usage_msg
    mov rdx, usage_len
    call write_all
    xor rdi, rdi
    jmp exit_process

; write_all(fd=rdi, buffer=rsi, length=rdx)
; Uses Linux x86-64 sys_write directly.
write_all:
    mov r8, rdi
    mov r9, rsi
    mov r10, rdx
.loop:
    test r10, r10
    jz .done
    mov eax, 1                  ; SYS_write
    mov rdi, r8
    mov rsi, r9
    mov rdx, r10
    syscall
    test rax, rax
    jle .done
    add r9, rax
    sub r10, rax
    jmp .loop
.done:
    ret

exit_process:
    mov eax, 60                 ; SYS_exit
    syscall

SECTION .rodata
not_ready_msg: db "SAFE: source compilation is not available yet; lexer is the next milestone.", 10
not_ready_len: equ $ - not_ready_msg
