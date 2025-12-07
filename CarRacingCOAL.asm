[org 0x100]
jmp start

;================================================================;
; DATA SEGMENT
;================================================================;

; --- User Info ---
player_name     times 30 db 0   
roll_number     times 30 db 0   
score           dw 0
score_str       times 10 db 0   

; --- Game Settings ---
current_lane    db 1    
player_row      dw 18
player_col      dw 37   
game_active     db 0
difficulty      dw 0    

; --- Timers ---
tick_count      dw 0
game_timer      dw 0    
timer_second    dw 0    
speed_counter   dw 0
; Spawning & Fuel Timers
timer_obstacle  dw 0
timer_coin      dw 0      
timer_fuel_spawn dw 0  
timer_fuel_dec  dw 0         
fuel_level      dw 5000 

; --- Music Variables ---
music_tick      dw 0        
note_index      dw 0        
is_music_on     db 1        

mario_notes     dw 1810, 1810, 1810, 0, 1710, 1810, 2032, 2280, 0
                dw 2032, 2032, 1810, 0, 2032, 2280, 2415, 2711, 0
                dw 1810, 1810, 1810, 0, 1710, 1810, 2032, 2280, 0
                dw 2032, 2032, 1810, 0, 2032, 2280, 2415, 2711, 0
                dw 2711, 2415, 2280, 2032, 0 

mario_len       equ 41      
mario_delays    dw 1, 1, 2, 1, 1, 1, 1, 3, 2
                dw 1, 1, 2, 1, 1, 1, 2, 3, 2
                dw 1, 1, 2, 1, 1, 1, 1, 3, 2
                dw 1, 1, 2, 1, 1, 1, 2, 3, 2
                dw 1, 1, 1, 3, 2

; --- Input Flags ---
key_up          db 0
key_down        db 0
key_left        db 0
key_right       db 0
key_esc         db 0
prev_left       db 0
prev_right      db 0

; --- ISR Storage ---
oldkb           dd 0 
oldtimer        dd 0 
rand_seed       dw 0

; --- Object Management ---
MAX_OBJECTS     equ 10
obj_active      times 10 db 0   
obj_type        times 10 db 0   ; 0=Obstacle, 1=Coin, 2=Fuel
obj_row         times 10 dw 0   
obj_col         times 10 dw 0   

; --- Strings & ASCII Art ---
str_title_1     db '  S U P E R    R A C E R  ', 0
str_title_2     db '   -- TURBO EDITION --    ', 0

art_car_1       db '        _______        ', 0
art_car_2       db '      //  ||\ \        ', 0
art_car_3       db '    _//___||_\ \_      ', 0
art_car_4       db '   )_     _      _(    ', 0
art_car_5       db '    |_|        |_|       ', 0

str_enter_name  db 'ENTER DRIVER NAME: ', 0
str_enter_roll  db 'ENTER LICENSE NO : ', 0

str_inst_t      db '--- MISSION BRIEFING ---', 0
str_inst_1      db '1. ARROWS : DRIVE', 0
str_inst_2      db '2. $      : POINTS', 0
str_inst_3      db '3. F      : FUEL', 0
str_inst_4      db '4. BLUE CAR = CRASH!', 0
str_press_ent   db '>> PRESS ENTER TO RACE <<', 0

str_start_msg   db 'READY... SET... KEY PRESS!', 0
str_pause       db '*** PAUSED ***', 0

str_gameover    db '!!! MISSION FAILED !!!', 0
str_cause_fuel  db 'CAUSE: EMPTY TANK', 0
str_cause_crash db 'CAUSE: FATAL CRASH', 0
str_cause_user  db 'CAUSE: ABORTED', 0
str_final_sc    db 'SCORE:', 0
str_final_nm    db 'DRIVER:', 0
str_restart     db 'SPACE: Menu | ESC: Quit', 0

str_menu_opt    db '[SPACE] START   [ESC] EXIT', 0

cause_ptr       dw 0

;================================================================;
; INTERRUPT SERVICE ROUTINES
;================================================================;
kbisr:
    push ax
    in al, 0x60
    cmp al, 0x48 
    je .ku
    cmp al, 0x50 
    je .kd
    cmp al, 0x4B 
    je .kl
    cmp al, 0x4D 
    je .kr
    cmp al, 0x01 
    je .ke
    cmp al, 0xC8 
    je .ru
    cmp al, 0xD0 
    je .rd
    cmp al, 0xCB 
    je .rl
    cmp al, 0xCD 
    je .rr
    cmp al, 0x81 
    je .re
    jmp .chain
.ku: mov byte [cs:key_up], 1
     jmp .ack
.kd: mov byte [cs:key_down], 1
     jmp .ack
.kl: mov byte [cs:key_left], 1
     jmp .ack
.kr: mov byte [cs:key_right], 1
     jmp .ack
.ke: mov byte [cs:key_esc], 1
     jmp .ack
.ru: mov byte [cs:key_up], 0
     jmp .ack
.rd: mov byte [cs:key_down], 0
     jmp .ack
.rl: mov byte [cs:key_left], 0
     jmp .ack
.rr: mov byte [cs:key_right], 0
     jmp .ack
.re: mov byte [cs:key_esc], 0
     jmp .ack
.ack:
    mov al, 0x20
    out 0x20, al
    pop ax
    iret
.chain:
    pop ax
    jmp far [cs:oldkb]

timerisr:
    push ax
    push bx
    push cx
    push si
    push dx
    push ds
    
    ; Setup DS = CS for ISR
    push cs
    pop ds

    inc word [tick_count]

    ; --- MULTITASKING MUSIC ---
    cmp byte [is_music_on], 0
    je .skip_music
    inc word [music_tick]
    mov bx, [note_index]
    shl bx, 1
    mov si, mario_delays
    add si, bx
    mov cx, [si]
    shl cx, 2               
    cmp word [music_tick], cx
    jl .skip_music             
    mov word [music_tick], 0
    inc word [note_index]
    cmp word [note_index], mario_len
    jl .play_next
    mov word [note_index], 0 
.play_next:
    mov bx, [note_index]
    shl bx, 1
    mov si, mario_notes
    add si, bx
    mov ax, [si]
    cmp ax, 0
    je .silence
    out 0x42, al
    mov al, ah
    out 0x42, al
    in al, 0x61
    or al, 3
    out 0x61, al
    jmp .skip_music
.silence:
    in al, 0x61
    and al, 0xFC        
    out 0x61, al
.skip_music:
    
    mov al, 0x20
    out 0x20, al
    
    pop ds
    pop dx
    pop si
    pop cx
    pop bx
    pop ax
    iret

;================================================================;
; UTILITIES & GRAPHICS
;================================================================;

stop_sound:
    in al, 0x61
    and al, 0xFC        
    out 0x61, al
    ret

play_crash_sound:
    mov dx, 500  
.crash_loop:
    mov ax, dx
    out 0x42, al
    mov al, ah
    out 0x42, al
    in al, 0x61
    or al, 3
    out 0x61, al
    
    push cx
    mov cx, 1000 
.d: loop .d
    pop cx
    
    inc dx
    cmp dx, 3000 
    jl .crash_loop
    call stop_sound
    ret

hide_cursor:
    push ax
    push cx
    mov ah, 0x01
    mov cx, 0x2000 
    int 0x10
    pop cx
    pop ax
    ret

show_cursor:
    push ax
    push cx
    mov ah, 0x01
    mov cx, 0x0607 
    int 0x10
    pop cx
    pop ax
    ret

set_cursor:
    push ax
    push bx
    push dx
    mov ah, 0x02
    mov bh, 0   
    int 0x10
    pop dx
    pop bx
    pop ax
    ret

clrscr_color:
    push es
    mov ax, 0xb800
    mov es, ax
    xor di, di
    mov al, ' '            
    mov cx, 2000
    rep stosw
    call hide_cursor
    pop es
    ret

clrscr:
    mov ah, 0x07        
    call clrscr_color
    ret

print_str:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    push bx                 
    mov ax, 0xb800
    mov es, ax
    mov al, dh
    mov bl, 80
    mul bl
    xor dh, dh
    add ax, dx
    shl ax, 1
    mov di, ax
    pop bx                  
    mov ah, bl              
.loop:
    lodsb
    cmp al, 0
    je .done
    stosw
    jmp .loop
.done:
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

draw_border:
    push ax
    push cx
    push di
    push es
    mov ax, 0xb800
    mov es, ax
    mov di, 0
    mov al, 220 
    mov ah, bl
    mov cx, 80
    rep stosw
    mov di, 3840
    mov cx, 80
    rep stosw
    mov cx, 23
    mov di, 160
.sides:
    push di
    mov al, 219
    stosw
    add di, 156
    stosw
    pop di
    add di, 160
    loop .sides
    pop es
    pop di
    pop cx
    pop ax
    ret

wipe_buffers:
    push es
    push cs
    pop es
    mov di, player_name
    mov cx, 30
    mov al, 0
    rep stosb
    mov di, roll_number
    mov cx, 30
    mov al, 0
    rep stosb
    pop es
    ret

num_to_str:
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push es
    push cs
    pop es
    mov di, score_str   
    mov bx, 10          
    xor cx, cx          
    test ax, ax         
    jnz .process_digits
    mov byte [di], '0'
    inc di
    jmp .terminate
.process_digits:
    xor dx, dx
    div bx              
    push dx             
    inc cx              
    test ax, ax         
    jnz .process_digits
.pop_digits:
    pop dx              
    add dl, '0'         
    mov [di], dl        
    inc di
    loop .pop_digits
.terminate:
    mov byte [di], 0    
    pop es
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    ret

wait_retrace:
    mov dx, 0x3DA
.vr:
    in al, dx
    test al, 8
    jz .vr
    ret

;================================================================;
; SCREENS
;================================================================;

screen_intro:
    mov ah, 0x1F ; White on Blue
    call clrscr_color
    mov bl, 0x1E ; Yellow on Blue
    call draw_border
    
    mov dh, 4
    mov dl, 25
    mov si, str_title_1
    mov bl, 0x1F ; Bright White
    call print_str
    
    mov dh, 6
    mov dl, 25
    mov si, str_title_2
    mov bl, 0x1B ; Cyan
    call print_str
    
    mov bl, 0x1E ; Yellow Car
    mov dh, 10
    mov dl, 28
    mov si, art_car_1
    call print_str
    inc dh
    mov si, art_car_2
    call print_str
    inc dh
    mov si, art_car_3
    call print_str
    inc dh
    mov si, art_car_4
    call print_str
    inc dh
    mov si, art_car_5
    call print_str

    mov dh, 18
    mov dl, 25
    mov si, str_menu_opt
    mov bl, 0x1A ; Green
    call print_str
    
    call hide_cursor
    ret

screen_input:
    call clrscr ; Black background
    mov bl, 0x03 ; Cyan border
    call draw_border
    
    ; Name Prompt
    mov dh, 8
    mov dl, 20
    mov si, str_enter_name
    mov bl, 0x0F ; White
    call print_str
    
    mov dh, 8
    mov dl, 39
    call set_cursor
    call show_cursor
    
    mov di, player_name
    call get_input_string

    ; Roll Prompt
    mov dh, 12
    mov dl, 20
    mov si, str_enter_roll
    mov bl, 0x0F
    call print_str
    
    mov dh, 12
    mov dl, 39
    call set_cursor
    call show_cursor
    
    mov di, roll_number
    call get_input_string
    
    call hide_cursor
    ret

get_input_string:
    push cx
    push es
    push cs
    pop es
    
    xor cx, cx
.wait_key:
    mov ah, 0
    int 0x16
    cmp al, 0x0D ; Enter
    je .done_inp
    cmp al, 0x08 ; Backspace
    je .backspace
    cmp cx, 20
    jae .wait_key
    
    stosb       ; Write char to variable (ES:DI)
    inc cx
    
    mov ah, 0x0E ; Echo to screen
    int 0x10
    jmp .wait_key
.backspace:
    cmp cx, 0
    je .wait_key
    dec di
    dec cx
    mov ah, 0x0E
    mov al, 0x08
    int 0x10
    mov al, 0x20
    int 0x10
    mov al, 0x08
    int 0x10
    jmp .wait_key
.done_inp:
    mov byte [di], 0  
    pop es
    pop cx
    ret

screen_instructions:
    mov ah, 0x1F ; Blue Background
    call clrscr_color
    mov bl, 0x1E ; Yellow Border
    call draw_border
    
    mov bl, 0x1F 
    mov dh, 6
    mov dl, 25
    mov si, str_inst_t
    call print_str
    
    mov dh, 9
    mov dl, 25
    mov si, str_inst_1
    call print_str
    mov dh, 11
    mov dl, 25
    mov si, str_inst_2
    call print_str
    mov dh, 13
    mov dl, 25
    mov si, str_inst_3
    call print_str
    mov dh, 15
    mov dl, 25
    mov si, str_inst_4
    call print_str
    
    mov bl, 0x1E ; Solid Yellow - NO BLINKING
    mov dh, 20
    mov dl, 25
    mov si, str_press_ent
    call print_str
    
    call hide_cursor
    
.wait_i:
    mov ah, 0
    int 0x16
    cmp al, 0x0D
    jne .wait_i
    ret

screen_game_over:
    call unhook_interrupts
    push cs
    pop ds

    mov ah, 0x4F ; White on Red
    call clrscr_color
    mov bl, 0x4E ; Yellow Border
    call draw_border
    
    mov dh, 4
    mov dl, 28
    mov si, str_gameover
    mov bl, 0x4F 
    call print_str
    
    mov dh, 7
    mov dl, 30
    mov si, [cause_ptr]
    mov bl, 0x4E ; Yellow
    call print_str

    ; Show Player Name
    mov dh, 10
    mov dl, 30
    mov si, str_final_nm
    mov bl, 0x4F
    call print_str
    
    mov dh, 10
    mov dl, 38
    mov si, player_name
    mov bl, 0x4F ; Bright White on Red
    call print_str
    
    ; Show Score
    mov dh, 13
    mov dl, 30
    mov si, str_final_sc
    mov bl, 0x4F
    call print_str
    
    mov ax, [score]
    call num_to_str
    mov dh, 13
    mov dl, 38
    mov si, score_str
    call print_str
    
    mov dh, 20
    mov dl, 25
    mov si, str_restart
    mov bl, 0x4F
    call print_str
    
    call hide_cursor

.wait_end:
    mov ah, 0
    int 0x16
    cmp al, 0x1B 
    je .do_exit
    cmp al, 0x20 
    je .do_restart
    jmp .wait_end

.do_exit:
    call stop_sound
    call clrscr      
    mov ax, 0x4c00
    int 0x21
.do_restart:
    jmp start_new_game 

;================================================================;
; GAME LOGIC (CORE)
;================================================================;
hook_interrupts:
    cli
    xor ax, ax
    mov es, ax
    mov ax, [es:8*4]
    mov [oldtimer], ax
    mov ax, [es:8*4+2]
    mov [oldtimer+2], ax
    mov ax, [es:9*4]
    mov [oldkb], ax
    mov ax, [es:9*4+2]
    mov [oldkb+2], ax
    mov word [es:8*4], timerisr
    mov [es:8*4+2], cs
    mov word [es:9*4], kbisr
    mov [es:9*4+2], cs
    sti
    ret

unhook_interrupts:
    cli
    xor ax, ax
    mov es, ax
    mov ax, [oldtimer]
    mov [es:8*4], ax
    mov ax, [oldtimer+2]
    mov [es:8*4+2], ax
    mov ax, [oldkb]
    mov [es:9*4], ax
    mov ax, [oldkb+2]
    mov [es:9*4+2], ax
    sti
    ret

rand_num:
    push dx
    push cx
    mov ax, [rand_seed]
    add ax, [tick_count]
    add ax, 0x1357
    rol ax, 3
    xor ax, [score]
    mov [rand_seed], ax
    pop cx
    pop dx
    ret

draw_background_static:
    mov ax, 0xb800
    mov es, ax
    xor di, di
    mov cx, 25
.bg_l:
    push cx
    
    ; 1. DRAW BROWN BACKGROUND FIRST (The bulldozer)
    mov ax, 0x6020 ; Brown Space
    mov cx, 15
    rep stosw      ; This advances DI by 30 bytes
    
    ; 2. NOW DRAW TREES ON TOP OF THE BROWN (Stamping)
    ; Check if we are in top 2 rows (HUD area). 25 down to 1.
    ; If cx > 23, we are in row 0 or 1. Skip trees.
    mov bx, [esp]  ; Peek at loop counter CX
    cmp bx, 23
    jg .skip_l_tree
    
    ; DI is currently at the END of the brown block.
    ; We write relative to DI to place trees.
    ; 30 bytes total width. 
    ; Tree 1 at offset 4 -> DI-26
    ; Tree 2 at offset 20 -> DI-10
    mov word [es:di-26], 0x6205 ; Green Club on Brown
    mov word [es:di-10], 0x6205 ; Green Club on Brown

.skip_l_tree:
    ; --- LEFT FENCE ---
    mov ax, 0x4020
    mov cx, 1
    rep stosw

    ; --- ROAD ---
    mov ax, 0x0720
    mov cx, 48
    rep stosw

    ; --- RIGHT FENCE ---
    mov ax, 0x4020 
    mov cx, 1
    rep stosw

    ; --- RIGHT BROWN BORDER ---
    mov ax, 0x6020
    mov cx, 15
    rep stosw
    
    ; Check for Right Trees
    mov bx, [esp]
    cmp bx, 23
    jg .skip_r_tree

    ; Draw Right Trees (Spade)
    mov word [es:di-26], 0x6206
    mov word [es:di-14], 0x6206

.skip_r_tree:
    pop cx
    loop .bg_l
    ret

scroll_road:
    mov ah, 0x07
    mov al, 0x01
    mov bh, 0x07
    mov ch, 0
    mov cl, 16
    mov dh, 24
    mov dl, 63
    int 0x10
    ret

draw_strip:
    mov ax, 0xb800
    mov es, ax
    mov di, (0 * 80 + 16) * 2
    mov cx, 48
    mov ax, 0x0720
    rep stosw
    inc word [tick_count] 
    test byte [tick_count], 4
    jz .skip
    mov ax, 0x7020
    mov di, (0 * 80 + 31) * 2
    mov [es:di], ax
    mov [es:di+2], ax
    mov di, (0 * 80 + 47) * 2
    mov [es:di], ax
    mov [es:di+2], ax
.skip:
    ret

draw_car:
    push di
    mov ax, 0x08DB        
    mov [es:di], ax
    add di, 2
    mov ah, bl            
    mov al, 0xDB          
    mov cx, 4
    rep stosw
    mov ax, 0x08DB        
    mov [es:di], ax
    pop di
    add di, 160
    push di
    mov ah, bl
    mov al, 0xDB
    mov cx, 6
    rep stosw
    pop di
    add di, 160
    push di
    mov ah, bl
    mov al, 0xDB
    mov cx, 6
    rep stosw
    pop di
    add di, 160
    push di
    mov ax, 0x08DB        
    mov [es:di], ax
    add di, 2
    mov ah, bl            
    mov al, 0xDB
    mov cx, 4
    rep stosw
    mov ax, 0x08DB        
    mov [es:di], ax
    pop di
    ret

move_player_logic:
    mov ax, 0xb800
    mov es, ax
    mov ax, [player_row]
    mov bx, 80
    mul bx
    add ax, [player_col]
    shl ax, 1
    mov di, ax
    sub di, 4
    mov cx, 10
    mov dx, 5
    mov ax, 0x0720
.cl_loop:
    push di
    push cx
    rep stosw
    pop cx
    pop di
    add di, 160
    dec dx
    jnz .cl_loop
    cmp byte [key_right], 1
    jne .rst_r
    cmp byte [prev_right], 1
    je .done_r
    cmp byte [current_lane], 2
    jae .mark_r
    inc byte [current_lane]
.mark_r:
    mov byte [prev_right], 1
    jmp .done_r
.rst_r:
    mov byte [prev_right], 0
.done_r:
    cmp byte [key_left], 1
    jne .rst_l
    cmp byte [prev_left], 1
    je .done_l
    cmp byte [current_lane], 0
    jbe .mark_l
    dec byte [current_lane]
.mark_l:
    mov byte [prev_left], 1
    jmp .done_l
.rst_l:
    mov byte [prev_left], 0
.done_l:
.chk_u:
    cmp byte [key_up], 1
    jne .chk_d
    cmp word [player_row], 1
    jbe .chk_d
    dec word [player_row]
.chk_d:
    cmp byte [key_down], 1
    jne .calc
    cmp word [player_row], 20
    jae .calc
    inc word [player_row]
.calc:
    cmp byte [current_lane], 0
    je .l0
    cmp byte [current_lane], 1
    je .l1
    mov word [player_col], 52
    jmp .done_m
.l0:
    mov word [player_col], 22
    jmp .done_m
.l1:
    mov word [player_col], 37
.done_m:
    ret

check_collision:
    push bx
    push cx
    push si
    xor bx, bx 
.check_loop:
    cmp bx, MAX_OBJECTS
    jb .loop_ok         
    jmp .no_collision
.loop_ok:
    mov si, obj_active
    add si, bx
    cmp byte [si], 0
    jne .is_active_obj 
    jmp .next_obj
.is_active_obj:
    mov si, obj_row
    shl bx, 1 
    add si, bx
    mov ax, [si]
    mov cx, [player_row]
    sub cx, 2
    cmp ax, cx
    jge .check_row_upper
    jmp .next_obj_restore
.check_row_upper:
    add cx, 6
    cmp ax, cx
    jle .check_cols
    jmp .next_obj_restore
.check_cols:
    shr bx, 1 
    mov si, obj_col
    shl bx, 1
    add si, bx
    mov ax, [si]
    mov cx, [player_col]
    sub cx, 3
    cmp ax, cx
    jge .check_col_upper
    jmp .next_obj_restore
.check_col_upper:
    add cx, 9
    cmp ax, cx
    jle .collision_confirmed
    jmp .next_obj_restore
.collision_confirmed:
    shr bx, 1
    mov si, obj_type
    add si, bx
    mov al, [si]
    cmp al, 0 
    je .hit_obstacle
    cmp al, 1 
    je .hit_coin
    cmp al, 2 
    je .hit_fuel
.hit_obstacle:
    mov si, obj_active
    add si, bx
    mov byte [si], 0
    pop si
    pop cx
    pop bx
    
    mov byte [is_music_on], 0 
    call stop_sound           
    call draw_spark_anim
    call play_crash_sound
    
    mov word [cause_ptr], str_cause_crash
    jmp game_over_trigger
.hit_coin:
    add word [score], 10
    mov si, obj_active
    add si, bx
    mov byte [si], 0
    jmp .next_obj
.hit_fuel:
    add word [fuel_level], 1000
    cmp word [fuel_level], 6000
    jbe .fuel_ok
    mov word [fuel_level], 6000
.fuel_ok:
    mov si, obj_active
    add si, bx
    mov byte [si], 0
    jmp .next_obj
.next_obj_restore:
    shr bx, 1
.next_obj:
    inc bx
    jmp .check_loop
.no_collision:
    pop si
    pop cx
    pop bx
    ret

draw_spark_anim:
    mov ax, 0xb800
    mov es, ax
    mov ax, [player_row]
    mov bx, 80
    mul bx
    add ax, [player_col]
    shl ax, 1
    mov di, ax
    
    mov cx, 6 
.anim_loop:
    mov word [es:di], 0x4E2A 
    mov word [es:di+2], 0xCF23 
    mov word [es:di-2], 0x4E2A 
    mov word [es:di-160], 0xCF23
    mov word [es:di+160], 0xCF23
    
    call delay_short
    
    mov word [es:di], 0x4C23 
    mov word [es:di+2], 0x4E2A 
    mov word [es:di-2], 0x4C23
    mov word [es:di-160], 0x4E2A
    mov word [es:di+160], 0x4E2A
    
    call delay_short
    loop .anim_loop
    ret

delay_short:
    push cx
    mov cx, 0x4000
.d: loop .d
    pop cx
    ret

move_objects:
    push bx
    push cx
    push si
    push di
    mov ax, 0xb800
    mov es, ax
    xor bx, bx
.obj_loop:
    cmp bx, MAX_OBJECTS
    jb .proc_move         
    jmp .done_objs
.proc_move:
    mov si, obj_active
    add si, bx
    cmp byte [si], 0
    jne .active_move    
    jmp .next_o
.active_move:
    push bx
    mov si, obj_row
    shl bx, 1
    add si, bx
    mov ax, [si]
    mov cx, 80
    mul cx
    shr bx, 1
    mov si, obj_col
    shl bx, 1
    add si, bx
    add ax, [si]
    shl ax, 1
    mov di, ax
    shr bx, 1
    mov si, obj_type
    add si, bx
    mov cl, [si]
    cmp cl, 0 
    je .clear_car
    mov ax, 0x0720
    mov [es:di], ax
    jmp .cleared
.clear_car:
    mov cx, 4
.clear_car_loop:
    push cx            
    push di
    mov ax, 0x0720
    mov cx, 6
    rep stosw          
    pop di
    add di, 160
    pop cx             
    loop .clear_car_loop
.cleared:
    pop bx
    mov si, obj_row
    push bx
    shl bx, 1
    add si, bx
    inc word [si]
    cmp word [si], 24
    jl .still_on
    
    ; Object Leaving Screen
    shr bx, 1
    
    mov si, obj_type
    add si, bx
    cmp byte [si], 0  
    jne .not_obs_point
    add word [score], 5 
.not_obs_point:
    
    mov si, obj_active
    add si, bx
    mov byte [si], 0
    pop bx
    jmp .next_o
.still_on:
    pop bx
    push bx
    mov si, obj_row
    shl bx, 1
    add si, bx
    mov ax, [si]
    mov cx, 80
    mul cx
    shr bx, 1
    mov si, obj_col
    shl bx, 1
    add si, bx
    add ax, [si]
    shl ax, 1
    mov di, ax
    shr bx, 1
    mov si, obj_type
    add si, bx
    mov cl, [si]
    cmp cl, 0
    je .draw_obstacle
    cmp cl, 1
    je .draw_coin
    mov ax, 0x0F46
    mov [es:di], ax
    jmp .drawn
.draw_coin:
    mov ax, 0x0E24
    mov [es:di], ax
    jmp .drawn
.draw_obstacle:
    mov bl, 0x09         
    call draw_car
    jmp .drawn            
.drawn:
    pop bx
.next_o:
    inc bx
    jmp .obj_loop
.done_objs:
    pop di
    pop si
    pop cx
    pop bx
    ret

check_lane_safe:
    push bx
    push cx
    push si
    mov bx, 0
.chk_lp:
    cmp bx, MAX_OBJECTS
    jae .safe
    
    mov si, obj_active
    add si, bx
    cmp byte [si], 1
    jne .nxt_iter
    
    mov si, obj_col
    push bx
    shl bx, 1       
    add si, bx
    pop bx          
    cmp [si], ax
    jne .nxt_iter
    
    mov si, obj_row
    push bx
    shl bx, 1       
    add si, bx
    pop bx          
    cmp word [si], 8
    jl .unsafe
    
.nxt_iter:
    inc bx          
    jmp .chk_lp

.unsafe:
    pop si
    pop cx
    pop bx
    or al, 1 
    ret
.safe:
    pop si
    pop cx
    pop bx
    xor al, al 
    ret

spawn_objects:
    mov ax, [difficulty]
    mov bx, 100
    xor dx, dx
    div bx
    mov bx, 20
    sub bx, ax
    cmp bx, 3
    jge .rates_ok
    mov bx, 3
.rates_ok:
    inc word [timer_obstacle]
    mov ax, [timer_obstacle]
    cmp ax, bx
    jge .do_spawn_obs
    jmp .check_coin
.do_spawn_obs:
    mov word [timer_obstacle], 0
    call spawn_obstacle
.check_coin:
    mov cx, bx
    shr cx, 1
    inc word [timer_coin]
    mov ax, [timer_coin]
    cmp ax, cx
    jge .do_spawn_coin
    jmp .check_fuel
.do_spawn_coin:
    mov word [timer_coin], 0
    call spawn_coin
.check_fuel:
    mov cx, bx
    shl cx, 1
    add cx, 5
    inc word [timer_fuel_spawn]
    mov ax, [timer_fuel_spawn]
    cmp ax, cx
    jge .do_spawn_fuel
    jmp .done_spawn
.do_spawn_fuel:
    mov word [timer_fuel_spawn], 0
    call spawn_fuel
.done_spawn:
    ret

spawn_obstacle:
    push bx
    push cx
    push dx
    push ax
    xor bx, bx
.find_slot:
    cmp bx, MAX_OBJECTS
    jae .no_slot
    mov si, obj_active
    add si, bx
    cmp byte [si], 0
    je .found_slot
    inc bx
    jmp .find_slot
.found_slot:
    call rand_num
    mov dx, 0
    mov cx, 3
    div cx
    cmp dx, 0
    je .obs_lane0
    cmp dx, 1
    je .obs_lane1
    mov ax, 52
    jmp .chk_safety
.obs_lane0:
    mov ax, 22
    jmp .chk_safety
.obs_lane1:
    mov ax, 37
.chk_safety:
    push ax
    call check_lane_safe
    pop ax
    jnz .no_slot 

    mov si, obj_active
    add si, bx
    mov byte [si], 1
    mov si, obj_type
    add si, bx
    mov byte [si], 0
    mov si, obj_row
    shl bx, 1
    add si, bx
    mov word [si], 0
    
    mov si, obj_col
    add si, bx
    mov [si], ax
.no_slot:
    pop ax
    pop dx
    pop cx
    pop bx
    ret

spawn_coin:
    push bx
    push cx
    push dx
    push ax
    xor bx, bx
.find_slot_c:
    cmp bx, MAX_OBJECTS
    jae .no_slot_c
    mov si, obj_active
    add si, bx
    cmp byte [si], 0
    je .found_slot_c
    inc bx
    jmp .find_slot_c
.found_slot_c:
    call rand_num
    mov dx, 0
    mov cx, 3
    div cx
    cmp dx, 0
    je .coin_lane0
    cmp dx, 1
    je .coin_lane1
    mov ax, 52
    jmp .chk_safety_c
.coin_lane0:
    mov ax, 22
    jmp .chk_safety_c
.coin_lane1:
    mov ax, 37
.chk_safety_c:
    push ax
    call check_lane_safe
    pop ax
    jnz .no_slot_c

    mov si, obj_active
    add si, bx
    mov byte [si], 1
    mov si, obj_type
    add si, bx
    mov byte [si], 1
    mov si, obj_row
    shl bx, 1
    add si, bx
    mov word [si], 0
    
    mov si, obj_col
    add si, bx
    mov [si], ax
.no_slot_c:
    pop ax
    pop dx
    pop cx
    pop bx
    ret

spawn_fuel:
    push bx
    push cx
    push dx
    push ax
    xor bx, bx
.find_slot_f:
    cmp bx, MAX_OBJECTS
    jae .no_slot_f
    mov si, obj_active
    add si, bx
    cmp byte [si], 0
    je .found_slot_f
    inc bx
    jmp .find_slot_f
.found_slot_f:
    call rand_num
    mov dx, 0
    mov cx, 3
    div cx
    cmp dx, 0
    je .fuel_lane0
    cmp dx, 1
    je .fuel_lane1
    mov ax, 52
    jmp .chk_safety_f
.fuel_lane0:
    mov ax, 22
    jmp .chk_safety_f
.fuel_lane1:
    mov ax, 37
.chk_safety_f:
    push ax
    call check_lane_safe
    pop ax
    jnz .no_slot_f

    mov si, obj_active
    add si, bx
    mov byte [si], 1
    mov si, obj_type
    add si, bx
    mov byte [si], 2
    mov si, obj_row
    shl bx, 1
    add si, bx
    mov word [si], 0
    
    mov si, obj_col
    add si, bx
    mov [si], ax
.no_slot_f:
    pop ax
    pop dx
    pop cx
    pop bx
    ret

draw_hud:
    push ax
    push bx
    push dx
    push si
    mov ax, 0xb800
    mov es, ax
    mov di, (0 * 80 + 1) * 2
    mov si, .str_score
    mov ah, 0x6F        
.print_score:
    lodsb
    cmp al, 0
    je .score_val
    stosw
    jmp .print_score
.score_val:
    mov ax, [score]
    call num_to_str
    mov si, score_str
.print_val:
    lodsb
    cmp al, 0             
    je .fuel_hud
    mov ah, 0x0E
    stosw
    jmp .print_val
.fuel_hud:
    mov di, (0 * 80 + 67) * 2
    mov si, .str_fuel
    mov ah, 0x6F        
.print_fuel:
    lodsb
    cmp al, 0
    je .clear_bar_area
    stosw
    jmp .print_fuel
.clear_bar_area:
    mov di, (1 * 80 + 67) * 2
    mov cx, 10
    mov ax, 0x6F20
    rep stosw
    mov ax, [fuel_level]
    mov bx, 500
    xor dx, dx
    div bx
    cmp ax, 10
    jbe .limit_ok
    mov ax, 10
.limit_ok:
    mov cx, ax
    cmp cx, 0
    je .no_fuel_bar
    mov di, (1 * 80 + 67) * 2
    mov ah, 0x6F
    mov al, 0xDB
.draw_bar:
    stosw
    loop .draw_bar
.no_fuel_bar:
    pop si
    pop dx
    pop bx
    pop ax
    ret

.str_score db 'Score: ', 0
.str_fuel  db 'Fuel:', 0

update_timers:
    inc word [timer_second]
    cmp word [timer_second], 18
    jl .fuel_check
    mov word [timer_second], 0
    inc word [game_timer]
    inc word [difficulty]
.fuel_check:
    inc word [timer_fuel_dec]
    cmp word [timer_fuel_dec], 3
    jl .done_timer
    mov word [timer_fuel_dec], 0
    sub word [fuel_level], 50
    cmp word [fuel_level], 0
    jle .out_of_fuel
    jmp .done_timer
.out_of_fuel:
    mov word [fuel_level], 0
    mov word [cause_ptr], str_cause_fuel
    jmp game_over_trigger
.done_timer:
    ret

game_loop:
    call draw_background_static
    call hide_cursor
    
    mov byte [game_active], 1
    mov word [tick_count], 0
    mov byte [is_music_on], 1
.main_loop:
    cmp byte [game_active], 0
    jne .check_pause
    jmp .exit_game
.check_pause:
    cmp byte [key_esc], 1
    jne .check_speed
    jmp .pause_game
.check_speed:
    mov ax, [tick_count]
    sub ax, [speed_counter]
    cmp ax, 2
    jge .do_update
    jmp .main_loop
.do_update:
    mov ax, [tick_count]
    mov [speed_counter], ax
    call scroll_road
    call draw_strip
    call update_timers
    call spawn_objects
    call move_objects
    call move_player_logic
    call check_collision
    mov ax, 0xb800
    mov es, ax
    mov ax, [player_row]
    mov bx, 80
    mul bx
    add ax, [player_col]
    shl ax, 1
    mov di, ax
    mov bl, 0x0C
    call draw_car
    call draw_hud
    call wait_retrace
    jmp .main_loop
.pause_game:
    mov ax, 0xb800
    mov es, ax
    mov di, (12 * 80 + 25) * 2
    mov si, str_pause
    mov ah, 0x4F
.print_pause:
    lodsb
    cmp al, 0
    je .wait_release
    stosw
    jmp .print_pause
.wait_release:
    ; Wait for user to let go of ESC first
    cmp byte [key_esc], 0
    jne .wait_release
.wait_pause:
    ; Wait for ESC press to resume
    cmp byte [key_esc], 1
    je .resume

    ; Check if 'Y' is pressed via BIOS (ISR does not trap 'Y')
    mov ah, 1
    int 0x16
    jz .wait_pause
    mov ah, 0
    int 0x16
    cmp al, 'y'
    je .user_quit
    cmp al, 'Y'
    je .user_quit
    jmp .wait_pause
.resume:
    mov byte [key_esc], 0 ; Clear flag
    call draw_background_static
    jmp .main_loop
.user_quit:
    mov word [cause_ptr], str_cause_user
    jmp game_over_trigger
.exit_game:
    ret

game_over_trigger:
    mov byte [game_active], 0
    call stop_sound
    call screen_game_over
    ret

;================================================================;
; MAIN FLOW
;================================================================;

start_new_game:
main_menu:
    mov word [score], 0
    mov word [game_timer], 0
    mov word [difficulty], 0
    mov word [fuel_level], 5000
    mov byte [current_lane], 1
    mov word [player_row], 18
    mov word [player_col], 37
    
    call wipe_buffers
    
    xor bx, bx
.clear_objs:
    cmp bx, MAX_OBJECTS
    jae .objs_cleared
    mov si, obj_active
    add si, bx
    mov byte [si], 0
    inc bx
    jmp .clear_objs
.objs_cleared:

    call screen_intro 
    
.wait_key:
    mov ah, 0
    int 0x16
    cmp al, 0x1B 
    je .do_exit
    cmp al, 0x20 
    je .start_screens
    jmp .wait_key

.start_screens:
    call screen_input
    call screen_instructions
    
    call clrscr
    mov dh, 12
    mov dl, 25
    mov si, str_start_msg
    mov bl, 0x0F 
    call print_str
    
    call hide_cursor
    
    mov ah, 0
    int 0x16 
    jmp .start_game

.do_exit:
    call stop_sound
    call clrscr
    mov ax, 0x4c00
    int 0x21
    
.start_game:
    call hook_interrupts
    call game_loop
    ret

start:
    call start_new_game
    mov ax, 0x4c00
    int 0x21