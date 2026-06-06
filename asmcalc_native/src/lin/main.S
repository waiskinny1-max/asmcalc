.intel_syntax noprefix

.global main
.extern XOpenDisplay
.extern XDefaultScreen
.extern XRootWindow
.extern XWhitePixel
.extern XBlackPixel
.extern XCreateSimpleWindow
.extern XSelectInput
.extern XMapWindow
.extern XStoreName
.extern XCreateGC
.extern XSetForeground
.extern XFillRectangle
.extern XDrawRectangle
.extern XDrawString
.extern XNextEvent
.extern XFlush
.extern strtod
.extern snprintf
.extern strlen

.equ WIN_W, 320
.equ WIN_H, 430
.equ DISP_X, 20
.equ DISP_Y, 20
.equ DISP_W, 280
.equ DISP_H, 58
.equ BTN_X, 20
.equ BTN_Y, 96
.equ BTN_W, 65
.equ BTN_H, 55
.equ GAP, 8
.equ CELL_W, 73
.equ CELL_H, 63
.equ EXPOSE, 12
.equ BUTTON_PRESS, 4
.equ EXPOSURE_MASK, 32768
.equ BUTTON_PRESS_MASK, 4
.equ EVENT_X, 64
.equ EVENT_Y, 68

.section .rodata
app_title:      .asciz "ASM DeskCalc"
fmt_num:        .asciz "%.12g"
err_text:       .asciz "Err"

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

.section .bss
.lcomm display, 8
.lcomm screen, 4
.lcomm rootwin, 8
.lcomm win, 8
.lcomm gc, 8
.lcomm whitepx, 8
.lcomm blackpx, 8
.lcomm ev, 192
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

main:
    push rbp
    mov rbp, rsp

    call reset_state

    xor rdi, rdi
    call XOpenDisplay
    test rax, rax
    jne .display_ok
    mov eax, 1
    leave
    ret
.display_ok:
    mov [rip + display], rax

    mov rdi, rax
    call XDefaultScreen
    mov [rip + screen], eax

    mov rdi, [rip + display]
    mov esi, [rip + screen]
    call XRootWindow
    mov [rip + rootwin], rax

    mov rdi, [rip + display]
    mov esi, [rip + screen]
    call XWhitePixel
    mov [rip + whitepx], rax

    mov rdi, [rip + display]
    mov esi, [rip + screen]
    call XBlackPixel
    mov [rip + blackpx], rax

    mov rdi, [rip + display]
    mov rsi, [rip + rootwin]
    mov edx, 80
    mov ecx, 80
    mov r8d, WIN_W
    mov r9d, WIN_H
    sub rsp, 8
    push qword ptr [rip + whitepx]   # background
    push qword ptr [rip + blackpx]   # border
    push 1                           # border width
    call XCreateSimpleWindow
    add rsp, 32
    mov [rip + win], rax

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov edx, EXPOSURE_MASK + BUTTON_PRESS_MASK
    call XSelectInput

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    lea rdx, [rip + app_title]
    call XStoreName

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    xor edx, edx
    xor ecx, ecx
    call XCreateGC
    mov [rip + gc], rax

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    call XMapWindow

.event_loop:
    mov rdi, [rip + display]
    lea rsi, [rip + ev]
    call XNextEvent

    mov eax, dword ptr [rip + ev]
    cmp eax, EXPOSE
    je .redraw
    cmp eax, BUTTON_PRESS
    jne .event_loop

    mov edi, dword ptr [rip + ev + EVENT_X]
    mov esi, dword ptr [rip + ev + EVENT_Y]
    call handle_click
.redraw:
    call draw_ui
    jmp .event_loop

# ------------------------------------------------------------
# State handling
# ------------------------------------------------------------
reset_state:
    push rbp
    mov rbp, rsp
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
    mov qword ptr [rip + acc], 0
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
    mov byte ptr [rip + error_flag], 0
    leave
    ret

set_error:
    push rbp
    mov rbp, rsp
    mov byte ptr [rip + input], 'E'
    mov byte ptr [rip + input + 1], 'r'
    mov byte ptr [rip + input + 2], 'r'
    mov byte ptr [rip + input + 3], 0
    mov qword ptr [rip + input_len], 3
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
    mov byte ptr [rip + error_flag], 1
    leave
    ret

parse_input:
    push rbp
    mov rbp, rsp
    lea rdi, [rip + input]
    xor rsi, rsi
    call strtod
    leave
    ret

format_xmm0_to_input:
    push rbp
    mov rbp, rsp
    lea rdi, [rip + input]
    mov esi, 64
    lea rdx, [rip + fmt_num]
    mov al, 1
    call snprintf
    lea rdi, [rip + input]
    call strlen
    mov [rip + input_len], rax
    mov byte ptr [rip + error_flag], 0
    leave
    ret

append_digit:
    push rbp
    mov rbp, rsp
    mov byte ptr [rip + saved_char], dil
    movzx eax, byte ptr [rip + saved_char]
    cmp byte ptr [rip + error_flag], 0
    je .Lad_not_err
    call reset_state
    movzx eax, byte ptr [rip + saved_char]
.Lad_not_err:
    cmp byte ptr [rip + new_input], 0
    je .Lad_append
    mov byte ptr [rip + input], al
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
    mov byte ptr [rip + new_input], 0
    jmp .Lad_done
.Lad_append:
    mov rdx, [rip + input_len]
    cmp rdx, 31
    jae .Lad_done
    cmp rdx, 1
    jne .Lad_append_real
    cmp byte ptr [rip + input], '0'
    jne .Lad_append_real
    mov byte ptr [rip + input], al
    jmp .Lad_done
.Lad_append_real:
    lea rcx, [rip + input]
    mov byte ptr [rcx + rdx], al
    inc rdx
    mov byte ptr [rcx + rdx], 0
    mov [rip + input_len], rdx
.Lad_done:
    leave
    ret

append_dot:
    push rbp
    mov rbp, rsp
    cmp byte ptr [rip + error_flag], 0
    je .Lap_not_err
    call reset_state
.Lap_not_err:
    cmp byte ptr [rip + new_input], 0
    je .Lap_scan
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], '.'
    mov byte ptr [rip + input + 2], 0
    mov qword ptr [rip + input_len], 2
    mov byte ptr [rip + new_input], 0
    jmp .Lap_done
.Lap_scan:
    lea rsi, [rip + input]
.Lap_loop:
    mov al, byte ptr [rsi]
    test al, al
    je .Lap_append
    cmp al, '.'
    je .Lap_done
    inc rsi
    jmp .Lap_loop
.Lap_append:
    mov rdx, [rip + input_len]
    cmp rdx, 31
    jae .Lap_done
    lea rcx, [rip + input]
    mov byte ptr [rcx + rdx], '.'
    inc rdx
    mov byte ptr [rcx + rdx], 0
    mov [rip + input_len], rdx
.Lap_done:
    leave
    ret

delete_digit:
    push rbp
    mov rbp, rsp
    cmp byte ptr [rip + new_input], 0
    jne .Ldel_done
    mov rax, [rip + input_len]
    cmp rax, 1
    jbe .Ldel_to_zero
    dec rax
    lea rcx, [rip + input]
    mov byte ptr [rcx + rax], 0
    mov [rip + input_len], rax
    jmp .Ldel_done
.Ldel_to_zero:
    mov byte ptr [rip + input], '0'
    mov byte ptr [rip + input + 1], 0
    mov qword ptr [rip + input_len], 1
.Ldel_done:
    leave
    ret

toggle_sign:
    push rbp
    mov rbp, rsp
    push rbx
    sub rsp, 8
    cmp byte ptr [rip + error_flag], 0
    jne .Lsign_done
    cmp byte ptr [rip + input], '0'
    jne .Lsign_check_minus
    cmp byte ptr [rip + input + 1], 0
    je .Lsign_done
.Lsign_check_minus:
    cmp byte ptr [rip + input], '-'
    jne .Lsign_insert_minus
    lea rsi, [rip + input + 1]
    lea rdi, [rip + input]
.Lsign_shift_left:
    mov al, byte ptr [rsi]
    mov byte ptr [rdi], al
    inc rsi
    inc rdi
    test al, al
    jne .Lsign_shift_left
    dec qword ptr [rip + input_len]
    jmp .Lsign_done
.Lsign_insert_minus:
    mov rcx, [rip + input_len]
    cmp rcx, 31
    jae .Lsign_done
    lea rbx, [rip + input]
.Lsign_shift_right:
    mov al, byte ptr [rbx + rcx]
    mov byte ptr [rbx + rcx + 1], al
    dec rcx
    cmp rcx, -1
    jne .Lsign_shift_right
    mov byte ptr [rip + input], '-'
    inc qword ptr [rip + input_len]
.Lsign_done:
    add rsp, 8
    pop rbx
    leave
    ret

compute_pending:
    push rbp
    mov rbp, rsp
    call parse_input
    movsd [rip + current], xmm0
    movsd xmm0, [rip + acc]
    movsd xmm1, [rip + current]
    movzx eax, byte ptr [rip + pending_op]
    cmp al, '+'
    je .Lcmp_add
    cmp al, '-'
    je .Lcmp_sub
    cmp al, '*'
    je .Lcmp_mul
    cmp al, '/'
    je .Lcmp_div
    jmp .Lcmp_done
.Lcmp_add:
    addsd xmm0, xmm1
    jmp .Lcmp_store
.Lcmp_sub:
    subsd xmm0, xmm1
    jmp .Lcmp_store
.Lcmp_mul:
    mulsd xmm0, xmm1
    jmp .Lcmp_store
.Lcmp_div:
    ucomisd xmm1, qword ptr [rip + zero64]
    jp .Lcmp_bad_div
    je .Lcmp_bad_div
    divsd xmm0, xmm1
    jmp .Lcmp_store
.Lcmp_bad_div:
    call set_error
    jmp .Lcmp_done
.Lcmp_store:
    movsd [rip + acc], xmm0
    call format_xmm0_to_input
.Lcmp_done:
    leave
    ret

operator_press:
    push rbp
    mov rbp, rsp
    mov byte ptr [rip + saved_op], dil
    cmp byte ptr [rip + error_flag], 0
    jne .Lop_done
    cmp byte ptr [rip + pending_op], 0
    je .Lop_no_pending
    cmp byte ptr [rip + new_input], 1
    je .Lop_set_only
    call compute_pending
    cmp byte ptr [rip + error_flag], 0
    jne .Lop_done
    jmp .Lop_set_only
.Lop_no_pending:
    call parse_input
    movsd [rip + acc], xmm0
.Lop_set_only:
    mov al, byte ptr [rip + saved_op]
    mov byte ptr [rip + pending_op], al
    mov byte ptr [rip + new_input], 1
.Lop_done:
    leave
    ret

equals_press:
    push rbp
    mov rbp, rsp
    cmp byte ptr [rip + error_flag], 0
    jne .Leq_done
    cmp byte ptr [rip + pending_op], 0
    je .Leq_done
    cmp byte ptr [rip + new_input], 1
    je .Leq_done
    call compute_pending
    mov byte ptr [rip + pending_op], 0
    mov byte ptr [rip + new_input], 1
.Leq_done:
    leave
    ret

on_button:
    push rbp
    mov rbp, rsp
    cmp edi, 0
    je .Lbtn_clear
    cmp edi, 1
    je .Lbtn_del
    cmp edi, 15
    je .Lbtn_eq
    cmp edi, 17
    je .Lbtn_dot
    cmp edi, 18
    je .Lbtn_sign
    cmp edi, 19
    je .Lbtn_done

    lea rcx, [rip + digit_map]
    movzx eax, byte ptr [rcx + rdi]
    test al, al
    je .Lbtn_try_op
    movzx edi, al
    call append_digit
    jmp .Lbtn_done
.Lbtn_try_op:
    lea rcx, [rip + op_map]
    movzx eax, byte ptr [rcx + rdi]
    test al, al
    je .Lbtn_done
    movzx edi, al
    call operator_press
    jmp .Lbtn_done
.Lbtn_clear:
    call reset_state
    jmp .Lbtn_done
.Lbtn_del:
    call delete_digit
    jmp .Lbtn_done
.Lbtn_eq:
    call equals_press
    jmp .Lbtn_done
.Lbtn_dot:
    call append_dot
    jmp .Lbtn_done
.Lbtn_sign:
    call toggle_sign
.Lbtn_done:
    leave
    ret

# ------------------------------------------------------------
# Mouse hit-test# ------------------------------------------------------------
# Mouse hit-test
# edi=x, esi=y
# ------------------------------------------------------------
handle_click:
    push rbp
    mov rbp, rsp
    sub edi, BTN_X
    jl .Lhit_done
    sub esi, BTN_Y
    jl .Lhit_done

    mov eax, edi
    xor edx, edx
    mov ecx, CELL_W
    div ecx
    cmp eax, 4
    jae .Lhit_done
    cmp edx, BTN_W
    jae .Lhit_done
    mov r8d, eax      # col

    mov eax, esi
    xor edx, edx
    mov ecx, CELL_H
    div ecx
    cmp eax, 5
    jae .Lhit_done
    cmp edx, BTN_H
    jae .Lhit_done
    mov r9d, eax      # row

    imul edi, r9d, 4
    add edi, r8d
    call on_button
.Lhit_done:
    leave
    ret

# ------------------------------------------------------------
# Drawing# ------------------------------------------------------------
# Drawing
# ------------------------------------------------------------
draw_ui:
    push rbp
    mov rbp, rsp
    push rbx
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8

    # white background
    mov rdi, [rip + display]
    mov rsi, [rip + gc]
    mov rdx, [rip + whitepx]
    call XSetForeground

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov rdx, [rip + gc]
    xor ecx, ecx
    xor r8d, r8d
    mov r9d, WIN_W
    sub rsp, 8
    push WIN_H
    call XFillRectangle
    add rsp, 16

    # black pen
    mov rdi, [rip + display]
    mov rsi, [rip + gc]
    mov rdx, [rip + blackpx]
    call XSetForeground

    # display border
    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov rdx, [rip + gc]
    mov ecx, DISP_X
    mov r8d, DISP_Y
    mov r9d, DISP_W
    sub rsp, 8
    push DISP_H
    call XDrawRectangle
    add rsp, 16

    # display text
    lea rdi, [rip + input]
    call strlen
    mov r12, rax
    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov rdx, [rip + gc]
    mov ecx, 30
    mov r8d, 57
    lea r9, [rip + input]
    sub rsp, 8
    push r12
    call XDrawString
    add rsp, 16

    xor r12d, r12d       # row
.row_loop:
    cmp r12d, 5
    jae .buttons_done
    xor r13d, r13d       # col
.col_loop:
    cmp r13d, 4
    jae .next_row
    mov eax, r12d
    imul eax, 4
    add eax, r13d
    mov r14d, eax        # idx
    cmp r14d, 19
    je .skip_button

    mov eax, r13d
    imul eax, CELL_W
    add eax, BTN_X
    mov r15d, eax        # x
    mov eax, r12d
    imul eax, CELL_H
    add eax, BTN_Y
    mov ebx, eax         # y

    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov rdx, [rip + gc]
    mov ecx, r15d
    mov r8d, ebx
    mov r9d, BTN_W
    sub rsp, 8
    push BTN_H
    call XDrawRectangle
    add rsp, 16

    lea r10, [rip + label_table]
    mov rax, qword ptr [r10 + r14*8]
    mov rdi, rax
    call strlen
    mov r11, rax
    lea r10, [rip + label_table]
    mov rax, qword ptr [r10 + r14*8]
    mov rdi, [rip + display]
    mov rsi, [rip + win]
    mov rdx, [rip + gc]
    lea ecx, [r15d + 22]
    lea r8d, [ebx + 35]
    mov r9, rax
    sub rsp, 8
    push r11
    call XDrawString
    add rsp, 16

.skip_button:
    inc r13d
    jmp .col_loop
.next_row:
    inc r12d
    jmp .row_loop
.buttons_done:
    mov rdi, [rip + display]
    call XFlush

    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    leave
    ret
