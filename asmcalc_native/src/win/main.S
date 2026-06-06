.intel_syntax noprefix

.global main
.extern GetModuleHandleA
.extern RegisterClassA
.extern CreateWindowExA
.extern ShowWindow
.extern UpdateWindow
.extern GetMessageA
.extern TranslateMessage
.extern DispatchMessageA
.extern DefWindowProcA
.extern PostQuitMessage
.extern SetWindowTextA
.extern strtod
.extern snprintf
.extern strlen

.equ WIN_W, 320
.equ WIN_H, 430
.equ DISP_ID, 900
.equ BTN_BASE, 1000
.equ DISP_X, 20
.equ DISP_Y, 20
.equ DISP_W, 280
.equ DISP_H, 58
.equ BTN_X, 20
.equ BTN_Y, 96
.equ BTN_W, 65
.equ BTN_H, 55
.equ CELL_W, 73
.equ CELL_H, 63

.equ WM_CREATE, 1
.equ WM_DESTROY, 2
.equ WM_COMMAND, 0x0111
.equ WS_OVERLAPPEDWINDOW, 0x00CF0000
.equ WS_VISIBLE, 0x10000000
.equ WS_CHILD, 0x40000000
.equ WS_BORDER, 0x00800000
.equ WS_TABSTOP, 0x00010000
.equ ES_RIGHT, 0x0002
.equ ES_READONLY, 0x0800
.equ BS_PUSHBUTTON, 0x00000000
.equ COLOR_WINDOW_PLUS_ONE, 6
.equ CW_USEDEFAULT, 0x80000000

.section .rodata
app_title:      .asciz "ASM DeskCalc"
class_name:     .asciz "AsmDeskCalcWnd"
edit_class:     .asciz "EDIT"
button_class:   .asciz "BUTTON"
fmt_num:        .asciz "%.12g"

lbl0: .asciz "C"
lbl1: .asciz "DEL"
lbl2: .asciz "/"
lbl3: .asciz "*"
lbl4: .asciz "7"
lbl5: .asciz "8"
lbl6: .asciz "9"
lbl7: .asciz "-"
lbl8: .asciz "4"
lbl9: .asciz "5"
lbl10: .asciz "6"
lbl11: .asciz "+"
lbl12: .asciz "1"
lbl13: .asciz "2"
lbl14: .asciz "3"
lbl15: .asciz "="
lbl16: .asciz "0"
lbl17: .asciz "."
lbl18: .asciz "+/-"
lbl19: .asciz ""

label_table:
    .quad lbl0, lbl1, lbl2, lbl3, lbl4, lbl5, lbl6, lbl7, lbl8, lbl9
    .quad lbl10, lbl11, lbl12, lbl13, lbl14, lbl15, lbl16, lbl17, lbl18, lbl19

digit_map:
    .byte 0,0,0,0,'7','8','9',0,'4','5','6',0,'1','2','3',0,'0',0,0,0
op_map:
    .byte 0,0,'/','*',0,0,0,'-',0,0,0,'+',0,0,0,0,0,0,0,0

.section .data
zero64:         .quad 0x0000000000000000
# WNDCLASSA, 72 bytes on Win64.
wc:
    .long 0                  # style
    .long 0                  # padding
    .quad WndProc            # lpfnWndProc
    .long 0                  # cbClsExtra
    .long 0                  # cbWndExtra
    .quad 0                  # hInstance, filled in main
    .quad 0                  # hIcon
    .quad 0                  # hCursor
    .quad COLOR_WINDOW_PLUS_ONE
    .quad 0                  # lpszMenuName
    .quad class_name         # lpszClassName

.section .bss
.lcomm hinst, 8
.lcomm hwnd_main, 8
.lcomm hwnd_display, 8
.lcomm msgbuf, 56
.lcomm input, 64
.lcomm input_len, 8
.lcomm acc, 8
.lcomm current, 8
.lcomm pending_op, 1
.lcomm new_input, 1
.lcomm error_flag, 1
.lcomm saved_op, 1
.lcomm saved_char, 1

.section .text

# ------------------------------------------------------------
# Win64 call notes:
# rcx, rdx, r8, r9 are the first four args.
# The caller allocates 32 bytes of shadow space before every call.
# ------------------------------------------------------------

main:
    push rbp
    mov rbp, rsp
    sub rsp, 32

    call reset_state

    xor rcx, rcx
    call GetModuleHandleA
    mov [rip + hinst], rax
    mov [rip + wc + 24], rax

    lea rcx, [rip + wc]
    call RegisterClassA

    # CreateWindowExA(0, class, title, style, x, y, w, h, 0, 0, hinst, 0)
    sub rsp, 96
    mov rax, CW_USEDEFAULT
    mov [rsp + 32], rax
    mov [rsp + 40], rax
    mov qword ptr [rsp + 48], WIN_W
    mov qword ptr [rsp + 56], WIN_H
    mov qword ptr [rsp + 64], 0
    mov qword ptr [rsp + 72], 0
    mov rax, [rip + hinst]
    mov [rsp + 80], rax
    mov qword ptr [rsp + 88], 0
    xor rcx, rcx
    lea rdx, [rip + class_name]
    lea r8, [rip + app_title]
    mov r9d, WS_OVERLAPPEDWINDOW + WS_VISIBLE
    call CreateWindowExA
    add rsp, 96
    mov [rip + hwnd_main], rax

    mov rcx, [rip + hwnd_main]
    mov edx, 1
    call ShowWindow

    mov rcx, [rip + hwnd_main]
    call UpdateWindow

.Lmsg_loop:
    lea rcx, [rip + msgbuf]
    xor rdx, rdx
    xor r8d, r8d
    xor r9d, r9d
    call GetMessageA
    test eax, eax
    jle .Lquit
    lea rcx, [rip + msgbuf]
    call TranslateMessage
    lea rcx, [rip + msgbuf]
    call DispatchMessageA
    jmp .Lmsg_loop
.Lquit:
    xor eax, eax
    add rsp, 32
    pop rbp
    ret

WndProc:
    push rbp
    mov rbp, rsp
    push rbx
    push rsi
    push rdi
    push r12
    push r13
    push r14
    push r15
    sub rsp, 40

    mov rbx, rcx      # hwnd
    mov rsi, rdx      # msg
    mov rdi, r8       # wParam
    mov r12, r9       # lParam

    cmp esi, WM_CREATE
    je .Lwm_create
    cmp esi, WM_COMMAND
    je .Lwm_command
    cmp esi, WM_DESTROY
    je .Lwm_destroy

.Ldefault:
    mov rcx, rbx
    mov rdx, rsi
    mov r8, rdi
    mov r9, r12
    call DefWindowProcA
    jmp .Lreturn

.Lwm_destroy:
    xor ecx, ecx
    call PostQuitMessage
    xor eax, eax
    jmp .Lreturn

.Lwm_command:
    mov eax, edi
    and eax, 0xffff
    sub eax, BTN_BASE
    cmp eax, 0
    jl .Lzero_return
    cmp eax, 19
    jg .Lzero_return
    mov edi, eax
    call on_button
    mov rcx, [rip + hwnd_display]
    lea rdx, [rip + input]
    call SetWindowTextA
.Lzero_return:
    xor eax, eax
    jmp .Lreturn

.Lwm_create:
    # Create display EDIT control.
    sub rsp, 96
    mov qword ptr [rsp + 32], DISP_X
    mov qword ptr [rsp + 40], DISP_Y
    mov qword ptr [rsp + 48], DISP_W
    mov qword ptr [rsp + 56], DISP_H
    mov [rsp + 64], rbx
    mov qword ptr [rsp + 72], DISP_ID
    mov rax, [rip + hinst]
    mov [rsp + 80], rax
    mov qword ptr [rsp + 88], 0
    xor rcx, rcx
    lea rdx, [rip + edit_class]
    lea r8, [rip + input]
    mov r9d, WS_CHILD + WS_VISIBLE + WS_BORDER + ES_RIGHT + ES_READONLY
    call CreateWindowExA
    add rsp, 96
    mov [rip + hwnd_display], rax

    xor r12d, r12d          # row
.Lrow_loop:
    cmp r12d, 5
    jae .Lcreated
    xor r13d, r13d          # col
.Lcol_loop:
    cmp r13d, 4
    jae .Lnext_row
    mov eax, r12d
    imul eax, 4
    add eax, r13d
    mov r14d, eax           # idx
    cmp r14d, 19
    je .Lskip_btn

    mov eax, r13d
    imul eax, CELL_W
    add eax, BTN_X
    mov r15d, eax           # x
    mov eax, r12d
    imul eax, CELL_H
    add eax, BTN_Y

    lea r10, [rip + label_table]
    mov r11, [r10 + r14*8]

    sub rsp, 96
    mov [rsp + 32], r15
    mov qword ptr [rsp + 40], rax
    mov qword ptr [rsp + 48], BTN_W
    mov qword ptr [rsp + 56], BTN_H
    mov [rsp + 64], rbx
    lea ecx, [r14d + BTN_BASE]
    mov [rsp + 72], rcx
    mov rcx, [rip + hinst]
    mov [rsp + 80], rcx
    mov qword ptr [rsp + 88], 0
    xor rcx, rcx
    lea rdx, [rip + button_class]
    mov r8, r11
    mov r9d, WS_CHILD + WS_VISIBLE + WS_TABSTOP + BS_PUSHBUTTON
    call CreateWindowExA
    add rsp, 96

.Lskip_btn:
    inc r13d
    jmp .Lcol_loop
.Lnext_row:
    inc r12d
    jmp .Lrow_loop
.Lcreated:
    xor eax, eax

.Lreturn:
    add rsp, 40
    pop r15
    pop r14
    pop r13
    pop r12
    pop rdi
    pop rsi
    pop rbx
    pop rbp
    ret

# ------------------------------------------------------------
# Calculator engine. Same behavior as Linux build.
# ------------------------------------------------------------
reset_state:
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
    mov qword ptr [rip + acc], 0
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
    mov byte ptr [rip + error_flag], 0
    ret

set_error:
    mov byte ptr [rip + input], 'E'
    mov byte ptr [rip + input + 1], 'r'
    mov byte ptr [rip + input + 2], 'r'
    mov byte ptr [rip + input + 3], 0
    mov qword ptr [rip + input_len], 3
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
    mov byte ptr [rip + error_flag], 1
    ret

parse_input:
    sub rsp, 32
    lea rcx, [rip + input]
    xor rdx, rdx
    call strtod
    add rsp, 32
    ret

format_xmm0_to_input:
    sub rsp, 32
    lea rcx, [rip + input]
    mov edx, 64
    lea r8, [rip + fmt_num]
    movsd xmm3, xmm0
    movq r9, xmm0
    call snprintf
    lea rcx, [rip + input]
    call strlen
    mov [rip + input_len], rax
    mov byte ptr [rip + error_flag], 0
    add rsp, 32
    ret

append_digit:
    mov byte ptr [rip + saved_char], dil
    movzx eax, byte ptr [rip + saved_char]
    cmp byte ptr [rip + error_flag], 0
    je .Lad_not_err_w
    call reset_state
    movzx eax, byte ptr [rip + saved_char]
.Lad_not_err_w:
    cmp byte ptr [rip + new_input], 0
    je .Lad_append_w
    mov byte ptr [rip + input], al
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
    mov byte ptr [rip + new_input], 0
    ret
.Lad_append_w:
    mov rdx, [rip + input_len]
    cmp rdx, 31
    jae .Lad_done_w
    cmp rdx, 1
    jne .Lad_append_real_w
    cmp byte ptr [rip + input], '0'
    jne .Lad_append_real_w
    mov byte ptr [rip + input], al
    ret
.Lad_append_real_w:
    lea rcx, [rip + input]
    mov byte ptr [rcx + rdx], al
    inc rdx
    mov byte ptr [rcx + rdx], 0
    mov [rip + input_len], rdx
.Lad_done_w:
    ret

append_dot:
    cmp byte ptr [rip + error_flag], 0
    je .Lap_not_err_w
    call reset_state
.Lap_not_err_w:
    cmp byte ptr [rip + new_input], 0
    je .Lap_scan_w
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], '.'
    mov byte ptr [rip + input + 2], 0
    mov qword ptr [rip + input_len], 2
    mov byte ptr [rip + new_input], 0
    ret
.Lap_scan_w:
    lea r10, [rip + input]
.Lap_loop_w:
    mov al, byte ptr [r10]
    test al, al
    je .Lap_append_w
    cmp al, '.'
    je .Lap_done_w
    inc r10
    jmp .Lap_loop_w
.Lap_append_w:
    mov rdx, [rip + input_len]
    cmp rdx, 31
    jae .Lap_done_w
    lea rcx, [rip + input]
    mov byte ptr [rcx + rdx], '.'
    inc rdx
    mov byte ptr [rcx + rdx], 0
    mov [rip + input_len], rdx
.Lap_done_w:
    ret

delete_digit:
    cmp byte ptr [rip + new_input], 0
    jne .Ldel_done_w
    mov rax, [rip + input_len]
    cmp rax, 1
    jbe .Ldel_to_zero_w
    dec rax
    lea rcx, [rip + input]
    mov byte ptr [rcx + rax], 0
    mov [rip + input_len], rax
    ret
.Ldel_to_zero_w:
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
.Ldel_done_w:
    ret

toggle_sign:
    cmp byte ptr [rip + error_flag], 0
    jne .Lsign_done_w
    cmp byte ptr [rip + input], '0'
    jne .Lsign_check_minus_w
    cmp byte ptr [rip + input + 1], 0
    je .Lsign_done_w
.Lsign_check_minus_w:
    cmp byte ptr [rip + input], '-'
    jne .Lsign_insert_minus_w
    lea r10, [rip + input + 1]
    lea r11, [rip + input]
.Lsign_shift_left_w:
    mov al, byte ptr [r10]
    mov byte ptr [r11], al
    inc r10
    inc r11
    test al, al
    jne .Lsign_shift_left_w
    dec qword ptr [rip + input_len]
    ret
.Lsign_insert_minus_w:
    mov rcx, [rip + input_len]
    cmp rcx, 31
    jae .Lsign_done_w
    lea r10, [rip + input]
.Lsign_shift_right_w:
    mov al, byte ptr [r10 + rcx]
    mov byte ptr [r10 + rcx + 1], al
    dec rcx
    cmp rcx, -1
    jne .Lsign_shift_right_w
    mov byte ptr [rip + input], '-'
    inc qword ptr [rip + input_len]
.Lsign_done_w:
    ret

compute_pending:
    call parse_input
    movsd [rip + current], xmm0
    movsd xmm0, [rip + acc]
    movsd xmm1, [rip + current]
    movzx eax, byte ptr [rip + pending_op]
    cmp al, '+'
    je .Lcmp_add_w
    cmp al, '-'
    je .Lcmp_sub_w
    cmp al, '*'
    je .Lcmp_mul_w
    cmp al, '/'
    je .Lcmp_div_w
    ret
.Lcmp_add_w:
    addsd xmm0, xmm1
    jmp .Lcmp_store_w
.Lcmp_sub_w:
    subsd xmm0, xmm1
    jmp .Lcmp_store_w
.Lcmp_mul_w:
    mulsd xmm0, xmm1
    jmp .Lcmp_store_w
.Lcmp_div_w:
    ucomisd xmm1, qword ptr [rip + zero64]
    jp .Lcmp_bad_div_w
    je .Lcmp_bad_div_w
    divsd xmm0, xmm1
    jmp .Lcmp_store_w
.Lcmp_bad_div_w:
    call set_error
    ret
.Lcmp_store_w:
    movsd [rip + acc], xmm0
    call format_xmm0_to_input
    ret

operator_press:
    mov byte ptr [rip + saved_op], dil
    cmp byte ptr [rip + error_flag], 0
    jne .Lop_done_w
    cmp byte ptr [rip + pending_op], 0
    je .Lop_no_pending_w
    cmp byte ptr [rip + new_input], 1
    je .Lop_set_only_w
    call compute_pending
    cmp byte ptr [rip + error_flag], 0
    jne .Lop_done_w
    jmp .Lop_set_only_w
.Lop_no_pending_w:
    call parse_input
    movsd [rip + acc], xmm0
.Lop_set_only_w:
    mov al, byte ptr [rip + saved_op]
    mov byte ptr [rip + pending_op], al
    mov byte ptr [rip + new_input], 1
.Lop_done_w:
    ret

equals_press:
    cmp byte ptr [rip + error_flag], 0
    jne .Leq_done_w
    cmp byte ptr [rip + pending_op], 0
    je .Leq_done_w
    cmp byte ptr [rip + new_input], 1
    je .Leq_done_w
    call compute_pending
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
.Leq_done_w:
    ret

on_button:
    cmp edi, 0
    je .Lbtn_clear_w
    cmp edi, 1
    je .Lbtn_del_w
    cmp edi, 15
    je .Lbtn_eq_w
    cmp edi, 17
    je .Lbtn_dot_w
    cmp edi, 18
    je .Lbtn_sign_w
    cmp edi, 19
    je .Lbtn_done_w
    lea rcx, [rip + digit_map]
    movzx eax, byte ptr [rcx + rdi]
    test al, al
    je .Lbtn_try_op_w
    movzx edi, al
    call append_digit
    ret
.Lbtn_try_op_w:
    lea rcx, [rip + op_map]
    movzx eax, byte ptr [rcx + rdi]
    test al, al
    je .Lbtn_done_w
    movzx edi, al
    call operator_press
    ret
.Lbtn_clear_w:
    call reset_state
    ret
.Lbtn_del_w:
    call delete_digit
    ret
.Lbtn_eq_w:
    call equals_press
    ret
.Lbtn_dot_w:
    call append_dot
    ret
.Lbtn_sign_w:
    call toggle_sign
.Lbtn_done_w:
    ret
