; SAFE lexer and Linux x86-64 ELF64 bootstrap.
; Input mode: safe --tokens <source-file>
; Identifiers are ASCII for now. String contents are treated as raw UTF-8 bytes.
; Escape-sequence semantics are intentionally not interpreted yet.

%macro TRY_KW 3
    cmp rbx, %3
    jne %%not_match
    lea rsi, [rel %1]
    mov rdi, r15
    mov rcx, %3
    repe cmpsb
    jne %%not_match
    lea rdi, [rel %2]
    jmp .emit_identifier
%%not_match:
%endmacro

%define SYS_read   0
%define SYS_write  1
%define SYS_open   2
%define SYS_close  3
%define SYS_exit   60
%define BUFFER_CAP 1048576

SECTION .rodata
usage_msg: db "SAFE compiler - lexer", 10
           db "Usage: safe --tokens <source-file>", 10
usage_len: equ $ - usage_msg
open_error: db "SAFE: cannot open source file.", 10
open_error_len: equ $ - open_error
read_error: db "SAFE: cannot read source file.", 10
read_error_len: equ $ - read_error
large_error: db "SAFE: source file exceeds the 1 MiB bootstrap limit.", 10
large_error_len: equ $ - large_error
tab_char: db 9
lf_char: db 10

; Token labels
t_eof: db "EOF",0
t_newline: db "NEWLINE",0
t_identifier: db "IDENTIFIER",0
t_integer: db "INTEGER",0
t_string: db "STRING",0
t_bad_string: db "ERROR_STRING",0
t_bad_byte: db "ERROR_BYTE",0
t_equal: db "EQUAL",0
t_equal_equal: db "EQUAL_EQUAL",0
t_bang: db "BANG",0
t_not_equal: db "NOT_EQUAL",0
t_less: db "LESS",0
t_less_equal: db "LESS_EQUAL",0
t_greater: db "GREATER",0
t_greater_equal: db "GREATER_EQUAL",0
t_plus: db "PLUS",0
t_plus_equal: db "PLUS_EQUAL",0
t_minus: db "MINUS",0
t_minus_equal: db "MINUS_EQUAL",0
t_star: db "STAR",0
t_star_equal: db "STAR_EQUAL",0
t_slash: db "SLASH",0
t_slash_equal: db "SLASH_EQUAL",0
t_percent: db "PERCENT",0
t_percent_equal: db "PERCENT_EQUAL",0
t_lbrace: db "LBRACE",0
t_rbrace: db "RBRACE",0
t_lbracket: db "LBRACKET",0
t_rbracket: db "RBRACKET",0
t_lparen: db "LPAREN",0
t_rparen: db "RPAREN",0
t_comma: db "COMMA",0
t_dot: db "DOT",0
t_backslash: db "BACKSLASH",0
t_colon: db "COLON",0

t_kw_var: db "KW_VAR",0
t_kw_mut: db "KW_MUT",0
t_kw_zone: db "KW_ZONE",0
t_kw_permanent: db "KW_PERMANENT",0
t_kw_garbage: db "KW_GARBAGE",0
t_kw_in: db "KW_IN",0
t_kw_compile: db "KW_COMPILE",0
t_kw_if: db "KW_IF",0
t_kw_else: db "KW_ELSE",0
t_kw_while: db "KW_WHILE",0
t_kw_for: db "KW_FOR",0
t_kw_next: db "KW_NEXT",0

SECTION .bss
source_buffer: resb BUFFER_CAP
had_error: resd 1

SECTION .text
GLOBAL _start

_start:
    ; Require: safe --tokens <path>
    mov rax, [rsp]
    cmp rax, 3
    jne .usage
    mov rsi, [rsp + 16]
    cmp byte [rsi], '-'
    jne .usage
    cmp byte [rsi + 1], '-'
    jne .usage
    cmp byte [rsi + 2], 't'
    jne .usage
    cmp byte [rsi + 3], 'o'
    jne .usage
    cmp byte [rsi + 4], 'k'
    jne .usage
    cmp byte [rsi + 5], 'e'
    jne .usage
    cmp byte [rsi + 6], 'n'
    jne .usage
    cmp byte [rsi + 7], 's'
    jne .usage
    cmp byte [rsi + 8], 0
    jne .usage

    ; Open source file read-only.
    mov rdi, [rsp + 24]
    mov eax, SYS_open
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js .open_failed
    mov rbx, rax

    ; Read at most BUFFER_CAP bytes.
    xor eax, eax
    mov rdi, rbx
    lea rsi, [rel source_buffer]
    mov edx, BUFFER_CAP
    syscall
    test rax, rax
    js .read_failed
    cmp rax, BUFFER_CAP
    jae .too_large
    mov r13, rax

    mov eax, SYS_close
    mov rdi, rbx
    syscall

    lea r12, [rel source_buffer]
    xor r14d, r14d
    mov dword [rel had_error], 0
    jmp .lex_loop

.usage:
    mov rdi, 1
    lea rsi, [rel usage_msg]
    mov edx, usage_len
    call write_all
    xor edi, edi
    jmp exit_process

.open_failed:
    mov rdi, 2
    lea rsi, [rel open_error]
    mov edx, open_error_len
    call write_all
    mov edi, 1
    jmp exit_process

.read_failed:
    mov eax, SYS_close
    mov rdi, rbx
    syscall
    mov rdi, 2
    lea rsi, [rel read_error]
    mov edx, read_error_len
    call write_all
    mov edi, 1
    jmp exit_process

.too_large:
    mov eax, SYS_close
    mov rdi, rbx
    syscall
    mov rdi, 2
    lea rsi, [rel large_error]
    mov edx, large_error_len
    call write_all
    mov edi, 1
    jmp exit_process

; Main scanner. r12=source, r13=length, r14=current byte offset.
.lex_loop:
    cmp r14, r13
    jae .emit_eof

    mov al, [r12 + r14]
    cmp al, ' '
    je .skip_space
    cmp al, 9
    je .skip_space
    cmp al, 13
    je .skip_space
    cmp al, 10
    je .newline

    ; Identifier start: ASCII letter or underscore.
    cmp al, 'A'
    jb .check_lower_start
    cmp al, 'Z'
    jbe .identifier
.check_lower_start:
    cmp al, 'a'
    jb .check_underscore
    cmp al, 'z'
    jbe .identifier
.check_underscore:
    cmp al, '_'
    je .identifier

    ; Decimal integer literal.
    cmp al, '0'
    jb .check_string
    cmp al, '9'
    jbe .number

.check_string:
    cmp al, '"'
    je .string

    jmp .operator

.skip_space:
    inc r14
    jmp .lex_loop

.newline:
    mov r15, r14
    mov ebx, 1
    inc r14
    lea rdi, [rel t_newline]
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    jmp .lex_loop

.identifier:
    mov r15, r14
    inc r14
.identifier_loop:
    cmp r14, r13
    jae .identifier_done
    mov al, [r12 + r14]
    cmp al, 'A'
    jb .identifier_lower
    cmp al, 'Z'
    jbe .identifier_advance
.identifier_lower:
    cmp al, 'a'
    jb .identifier_digit
    cmp al, 'z'
    jbe .identifier_advance
.identifier_digit:
    cmp al, '0'
    jb .identifier_underscore
    cmp al, '9'
    jbe .identifier_advance
.identifier_underscore:
    cmp al, '_'
    jne .identifier_done
.identifier_advance:
    inc r14
    jmp .identifier_loop
.identifier_done:
    mov rbx, r14
    sub rbx, r15

    ; Reserved words. A non-match remains an ordinary identifier.
    TRY_KW kw_var, t_kw_var, 3
    TRY_KW kw_mut, t_kw_mut, 3
    TRY_KW kw_zone, t_kw_zone, 4
    TRY_KW kw_permanent, t_kw_permanent, 9
    TRY_KW kw_garbage, t_kw_garbage, 7
    TRY_KW kw_in, t_kw_in, 2
    TRY_KW kw_compile, t_kw_compile, 7
    TRY_KW kw_if, t_kw_if, 2
    TRY_KW kw_else, t_kw_else, 4
    TRY_KW kw_while, t_kw_while, 5
    TRY_KW kw_for, t_kw_for, 3
    TRY_KW kw_next, t_kw_next, 4
    lea rdi, [rel t_identifier]
    jmp .emit_identifier

.emit_identifier:
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    jmp .lex_loop

.number:
    mov r15, r14
    inc r14
.number_loop:
    cmp r14, r13
    jae .number_done
    mov al, [r12 + r14]
    cmp al, '0'
    jb .number_done
    cmp al, '9'
    ja .number_done
    inc r14
    jmp .number_loop
.number_done:
    mov rbx, r14
    sub rbx, r15
    lea rdi, [rel t_integer]
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    jmp .lex_loop

.string:
    mov r15, r14
    inc r14
.string_loop:
    cmp r14, r13
    jae .unterminated_string
    mov al, [r12 + r14]
    cmp al, 10
    je .unterminated_string
    cmp al, '"'
    je .string_closed
    inc r14
    jmp .string_loop
.string_closed:
    inc r14
    mov rbx, r14
    sub rbx, r15
    lea rdi, [rel t_string]
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    jmp .lex_loop
.unterminated_string:
    mov rbx, r14
    sub rbx, r15
    lea rdi, [rel t_bad_string]
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    mov dword [rel had_error], 1
    jmp .lex_loop

; Operators and delimiters. Two-character operators are checked first.
.operator:
    mov r15, r14
    mov al, [r12 + r14]
    mov ebx, 1

    cmp al, '='
    je .op_equal
    cmp al, '!'
    je .op_bang
    cmp al, '<'
    je .op_less
    cmp al, '>'
    je .op_greater
    cmp al, '+'
    je .op_plus
    cmp al, '-'
    je .op_minus
    cmp al, '*'
    je .op_star
    cmp al, '/'
    je .op_slash
    cmp al, '%'
    je .op_percent
    cmp al, '{'
    je .op_lbrace
    cmp al, '}'
    je .op_rbrace
    cmp al, '['
    je .op_lbracket
    cmp al, ']'
    je .op_rbracket
    cmp al, '('
    je .op_lparen
    cmp al, ')'
    je .op_rparen
    cmp al, ','
    je .op_comma
    cmp al, '.'
    je .op_dot
    cmp al, 92
    je .op_backslash
    cmp al, ':'
    je .op_colon
    jmp .bad_byte

.op_equal:
    lea rdi, [rel t_equal]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_equal_equal]
    inc ebx
    jmp .operator_emit
.op_bang:
    lea rdi, [rel t_bang]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_not_equal]
    inc ebx
    jmp .operator_emit
.op_less:
    lea rdi, [rel t_less]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_less_equal]
    inc ebx
    jmp .operator_emit
.op_greater:
    lea rdi, [rel t_greater]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_greater_equal]
    inc ebx
    jmp .operator_emit
.op_plus:
    lea rdi, [rel t_plus]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_plus_equal]
    inc ebx
    jmp .operator_emit
.op_minus:
    lea rdi, [rel t_minus]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_minus_equal]
    inc ebx
    jmp .operator_emit
.op_star:
    lea rdi, [rel t_star]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_star_equal]
    inc ebx
    jmp .operator_emit
.op_slash:
    lea rdi, [rel t_slash]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_slash_equal]
    inc ebx
    jmp .operator_emit
.op_percent:
    lea rdi, [rel t_percent]
    cmp r14, r13
    jae .operator_emit
    cmp byte [r12 + r14 + 1], '='
    jne .operator_emit
    lea rdi, [rel t_percent_equal]
    inc ebx
    jmp .operator_emit
.op_lbrace:    lea rdi, [rel t_lbrace]    ; fall through
    jmp .operator_emit
.op_rbrace:    lea rdi, [rel t_rbrace]
    jmp .operator_emit
.op_lbracket:  lea rdi, [rel t_lbracket]
    jmp .operator_emit
.op_rbracket:  lea rdi, [rel t_rbracket]
    jmp .operator_emit
.op_lparen:    lea rdi, [rel t_lparen]
    jmp .operator_emit
.op_rparen:    lea rdi, [rel t_rparen]
    jmp .operator_emit
.op_comma:     lea rdi, [rel t_comma]
    jmp .operator_emit
.op_dot:       lea rdi, [rel t_dot]
    jmp .operator_emit
.op_backslash: lea rdi, [rel t_backslash]
    jmp .operator_emit
.op_colon:     lea rdi, [rel t_colon]
    jmp .operator_emit

.operator_emit:
    add r14, rbx
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    jmp .lex_loop

.bad_byte:
    mov ebx, 1
    lea rdi, [rel t_bad_byte]
    mov rsi, r12
    add rsi, r15
    mov rdx, rbx
    call emit_token
    inc r14
    mov dword [rel had_error], 1
    jmp .lex_loop

.emit_eof:
    lea rdi, [rel t_eof]
    mov rsi, r12
    add rsi, r14
    xor edx, edx
    call emit_token
    mov edi, [rel had_error]
    jmp exit_process

; Emit: TOKEN_NAME<TAB>original_lexeme<LF>
; Inputs: rdi=zero-terminated token name, rsi=lexeme pointer, rdx=lexeme length.
emit_token:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov r12, rdi
    mov r13, rsi
    mov r14, rdx
    xor edx, edx
.token_name_length:
    cmp byte [r12 + rdx], 0
    je .token_name_ready
    inc rdx
    jmp .token_name_length
.token_name_ready:
    mov rdi, 1
    mov rsi, r12
    call write_all
    mov rdi, 1
    lea rsi, [rel tab_char]
    mov edx, 1
    call write_all
    mov rdi, 1
    mov rsi, r13
    mov rdx, r14
    call write_all
    mov rdi, 1
    lea rsi, [rel lf_char]
    mov edx, 1
    call write_all
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret

; write_all(fd=rdi, buffer=rsi, length=rdx)
write_all:
    push rbx
    mov rbx, rdi
    mov r8, rsi
    mov r9, rdx
.write_loop:
    test r9, r9
    jz .write_done
    mov eax, SYS_write
    mov rdi, rbx
    mov rsi, r8
    mov rdx, r9
    syscall
    test rax, rax
    jle .write_done
    add r8, rax
    sub r9, rax
    jmp .write_loop
.write_done:
    pop rbx
    ret

exit_process:
    mov eax, SYS_exit
    syscall

; Keyword byte strings used by TRY_KW.
kw_var:       db "var"
kw_mut:       db "mut"
kw_zone:      db "zone"
kw_permanent: db "permanent"
kw_garbage:   db "garbage"
kw_in:        db "in"
kw_compile:   db "compile"
kw_if:        db "if"
kw_else:      db "else"
kw_while:     db "while"
kw_for:       db "for"
kw_next:      db "next"
