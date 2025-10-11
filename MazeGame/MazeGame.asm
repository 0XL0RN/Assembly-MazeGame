; MazeGame.asm
.586
.model flat, stdcall
option casemap:none

; Link in the CRT.
includelib libcmt.lib
includelib libvcruntime.lib
includelib libucrt.lib
includelib legacy_stdio_definitions.lib

extern printf:near
extern scanf:near
extern _getch:near
extern system:near
extern rand:near

.data
    ; Map Data
    Map         db '.', '@', '.', '.', '.', '.', '.', '.'
                db '.', '.', '.', 'T', '.', '.', '.', '.'
                db '.', '.', '.', '.', '.', '!', '.', 'T'
                db '.', '.', '.', '.', '.', '.', '.', '.'
                db '.', 'T', '.', '.', '.', '.', '.', '.'
                db '.', '.', '.', '.', 'T', '.', 'T', '.'
                db '.', '.', '.', '.', '.', 'X', '.', '.'
                db '.', '.', '.', 'T', '.', 'T', '.', '.'

    MapWidth         dd  8       ; x axis
    MapHeight        dd  8       ; y axis
    PlayerPosition   dd  1       ; Player Index
    EnemyPosition    dd  21      ; Enemy Index

    ; Objects
    Player      db '@', 0
    Floor       db '.', 0
    Wall        db '#', 0
    Trap        db 'T', 0
    Enemy       db '!', 0
    Exit        db 'X', 0

    ; Print Statements
    PrintControl db "---[w a s d]->q", 0
    PrintYouWin  db "You Win!", 0
    PrintYouLose db "Game Over!", 0
    PrintQuit    db "Goodbye", 0

    ; Str Util
    Newline     db 0Ah, 0
    CharFormat  db '%c ', 0
    Cls         db 'cls', 0 
    PauseCnsl   db 'pause', 0

.code

;----------------------
; Main
;----------------------
main proc C
    push ebp
    mov ebp, esp

    call GameLoop

    mov esp, ebp
    pop ebp
    ret    
main endp

;----------------------
; GameLoop
;----------------------
GameLoop proc
    push ebp
    mov ebp, esp

    ; Start Normal
    mov eax, 0
TopLoop:
    ; Draw
    call DisplayMap

    ; Update
    call Update

    ; Check Quit
    cmp eax, 0
    je TopLoop

    ; Render Last Frame
    call DisplayMap
    call SystemPause

    mov esp, ebp
    pop ebp
    ret    
GameLoop endp

;----------------------
; Update
;----------------------
Update proc
    push ebp
    mov  ebp, esp

    call TryMovePlayer
    cmp eax, 0
    jne Done

    call TryMoveEnemy

Done:
    mov  esp, ebp
    pop  ebp
    ret
Update endp

;----------------------
; Update Map
;----------------------
UpdateMap proc
    push ebp
    mov ebp, esp

    ; esi = &Map
    mov esi, offset Map
    mov ebx, [ebp+8]

    ; Replace old position with floor
    mov dl, Floor
    mov [esi + ebx], dl

    ; Check for special tile at new position
    mov dl, Exit
    cmp [esi + eax], dl
    je Win

    mov dl, Trap
    cmp [esi + eax], dl
    je Lost

    mov dl, Enemy
    cmp [esi + eax], dl
    je Lost

    ; Otherwise, place player at new position
    mov dl, Player
    mov [esi + eax], dl

    mov eax, 0      ; return code = 0 (normal)
    jmp Done
Win:
    mov dl, Player
    mov [esi + eax], dl
    mov eax, 1      ; return code = 1 (win)
    jmp Done
Lost:
    mov eax, 2      ; return code = 2 (loss)
Done:
    mov esp, ebp
    pop ebp
    ret
UpdateMap endp


;----------------------
; Try Move Player
;----------------------
TryMovePlayer proc
    push ebp
    mov ebp, esp

    mov ebx, PlayerPosition

    call _getch
    mov edi, eax

    cmp edi, 'q'
    je Quit

    push ebx  ; player positon
    push edi  ; input
    call Move
    add esp, 4

    mov PlayerPosition, eax
    call UpdateMap
    add esp, 4
    jmp Done
Quit:
    mov eax, 3
Done:
    mov esp, ebp
    pop ebp
    ret
TryMovePlayer endp

;----------------------
; Try Move Enemy
;----------------------
TryMoveEnemy proc
 push ebp
    mov ebp, esp

    ; Generate random number for direction
    call rand
    xor edx, edx
    mov ebx, 4        
    idiv ebx          ; Random number between 0 and 3 in edx

    cmp edx, 0
    je MoveUp
    cmp edx, 1
    je MoveDown
    cmp edx, 2
    je MoveLeft
    cmp edx, 3
    je MoveRight
    jmp DirectionSet

MoveUp:
    mov edi, 'w'
    jmp DirectionSet
MoveDown:
    mov edi, 's'
    jmp DirectionSet
MoveLeft:
    mov edi, 'a'
    jmp DirectionSet
MoveRight:
    mov edi, 'd'

DirectionSet:
    mov ebx, EnemyPosition

    push ebx          ; current position
    push edi          ; direction
    call Move         ; new position in eax
    add esp, 8

    ; eax = new position
    mov esi, offset Map

    ; Check if new tile is a Trap or Exit
    mov dl, [esi + eax]
    cmp dl, Trap
    je Done
    cmp dl, Exit
    je Done


    mov ebx, EnemyPosition
    mov dl, Floor
    mov [esi + ebx], dl

    ; Set new enemy position
    mov dl, Enemy
    mov [esi + eax], dl

    ; Update enemy position
    mov EnemyPosition, eax
    jmp Done

Done:
    mov eax, 0
    mov esp, ebp
    pop ebp
    ret
TryMoveEnemy endp

;----------------------
; Generalized Move
;----------------------
Move proc
    push ebp
    mov ebp, esp

    mov eax, [ebp+12]     ; eax = current position
    mov ecx, [ebp+8]      ; ecx = input char w,s,a,d

    mov esi, MapWidth     ; esi = MapWidth
    mov edi, MapHeight    ; edi = MapHeight

    ; (row = pos / MapWidth) & column (col = pos % MapWidth)
    mov edx, 0
    mov ebx, eax          ; ebx = original position
    div esi               ; eax = row, edx = col
    mov ebx, eax          ; row = ebx
    mov edx, edx          ; col = edx

    ; original position to eax
    mov eax, [ebp+12]

    cmp ecx, 'w'
    je MoveUp
    cmp ecx, 's'
    je MoveDown
    cmp ecx, 'a'
    je MoveLeft
    cmp ecx, 'd'
    je MoveRight
    jmp Done

MoveUp:
    cmp ebx, 0            ; if row == 0
    je CancelMove
    sub eax, MapWidth
    jmp Done
MoveDown:
    mov ecx, MapHeight
    dec ecx               ; last row index
    cmp ebx, ecx
    je CancelMove
    add eax, MapWidth
    jmp Done
MoveLeft:
    cmp edx, 0            ; if col == 0
    je CancelMove
    sub eax, 1
    jmp Done
MoveRight:
    mov ecx, MapWidth
    dec ecx               ; last col index
    cmp edx, ecx
    je CancelMove
    add eax, 1
    jmp Done
CancelMove:
    mov eax, [ebp+12]     ; restore original position if invalid move
Done:
    mov esp, ebp
    pop ebp
    ret
Move endp

;----------------------
; DisplayMap
;----------------------
DisplayMap proc
    push ebp
    mov ebp, esp

    sub esp, 8
    mov dword ptr [ebp-4], 0 ; x
    mov dword ptr [ebp-8], 0 ; y
    mov esi, offset Map
    mov edi, eax

    call ClearScreen

HeightLoop:

    WidthLoop:

        mov eax, [ebp-4]
        mov ebx, [ebp-8]
        imul ebx, MapWidth
        add eax, ebx
        mov eax, [esi+eax]

        push eax
        call PrintChar
        add esp, 4

        inc dword ptr [ebp-4]
        mov ebx, MapWidth
        cmp dword ptr[ebp-4], ebx
        jl WidthLoop

    call PrintNewline

    mov dword ptr [ebp-4], 0
    inc dword ptr [ebp-8]
    mov ebx, MapHeight
    cmp dword ptr[ebp-8], ebx
    jl HeightLoop

    push edi
    call PrintQuitStatement
    add esp, 4

    mov esp, ebp
    pop ebp
    ret
DisplayMap endp

;----------------------
; Print Quit Statement
;----------------------
PrintQuitStatement proc
    push ebp
    mov ebp, esp

    cmp dword ptr [ebp+8], 0
    je ControlStatement
    cmp dword ptr [ebp+8], 1
    je WinStatement
    cmp dword ptr [ebp+8], 2
    je LoseStatement
    cmp dword ptr [ebp+8], 3
    je QuitStatement
    jmp Done

ControlStatement:
    push offset PrintControl
    call printf
    add esp, 4
    jmp Done
WinStatement:
    push offset PrintYouWin
    call printf
    add esp, 4
    jmp Done
LoseStatement:
    push offset PrintYouLose
    call printf
    add esp, 4
    jmp Done
QuitStatement:
    push offset PrintQuit
    call printf
    add esp, 4
    jmp Done
Done:
    mov esp, ebp
    pop ebp
    ret
PrintQuitStatement endp

;----------------------
; Print Char
;----------------------
PrintChar proc
    push ebp
    mov ebp, esp

    push [ebp+8]
    push offset CharFormat
    call printf
    add esp, 8

    mov esp, ebp
    pop ebp
    ret
PrintChar endp

;----------------------
; Print New line
;----------------------
PrintNewline proc
    push ebp
    mov ebp, esp

	push offset Newline
	call printf
	add esp, 4
        
    mov esp, ebp
    pop ebp
    ret
PrintNewline endp

;----------------------
; ClearScreen = system("cls");
;----------------------
ClearScreen proc
    push ebp
    mov ebp, esp

    push offset Cls
    call system
    add esp, 4

    mov esp, ebp
    pop ebp
    ret
ClearScreen endp

;----------------------
; System Pause
;----------------------
SystemPause proc
    push ebp
    mov ebp, esp

    push offset PauseCnsl
    call system
    add esp, 4

    mov esp, ebp
    pop ebp
    ret
SystemPause endp

END