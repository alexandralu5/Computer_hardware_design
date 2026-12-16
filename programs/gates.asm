; Эмулятор логических операций. После расширения знака −256 даёт 0xFF00.
; R1 — база портов, R7 — маска младшего бита.
    LI R1, -256
    LI R7, 1

; Одним чтением KEYS получаем обе кнопки. Сдвигаем биты 4 и 5
; в младшие позиции и выделяем A в R3, B в R4.
loop:
    LOAD R2, 0(R1)
    LI R6, -4
    SHIFT R2, R2, R6
    AND R3, R2, R7
    LI R6, -1
    SHIFT R4, R2, R6
    AND R4, R4, R7

    ; DIP по адресу FF01 выбирает AND (0), OR (1) или XOR (2).
    LOAD R5, 1(R1)
    BEQ R5, R0, both
    BEQ R5, R7, either
    LI R6, 2
    BNE R5, R6, invalid
    XOR R2, R3, R4
    JUMP show
both:
    AND R2, R3, R4
    JUMP show
either:
    OR R2, R3, R4
    JUMP show
invalid:
    ; Резервный код 3 гасит индикатор.
    LI R2, 0

; Выводим результат в LED по адресу FF02 и снова опрашиваем входы.
show:
    STORE R2, 2(R1)
    JUMP loop
