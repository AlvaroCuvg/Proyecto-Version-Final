;Alvaro Contreras
; 3/18/2026
; Programación de microcontroladores
; Descripción: En este programa se recreo un reloj, donde se puede ver la hora, la fehca
;				, se puede configurar para cambiar la hora o la fecha, tambien se le agrego
;				una alarma programable donde se coloca la hora a la que quieras que se encienda
;				la alarma y se prende una led como señal.
;
;





.include "M328PDEF.inc"

; SRAM
.dseg
hora:              .byte 1
minuto:            .byte 1
segundo:           .byte 1

dia:               .byte 1
mes:               .byte 1

alarma_hora:       .byte 1
alarma_minuto:     .byte 1

digito1:           .byte 1
digito2:           .byte 1
digito3:           .byte 1
digito4:           .byte 1

flag_1s:           .byte 1
selector_mux:      .byte 1

tick_500ms:        .byte 1
tick_1s:           .byte 1
estado_dp:         .byte 1

alarma_activa:     .byte 1

modo:              .byte 1
flags_botones:     .byte 1
bloqueo_inicio:    .byte 1


; CODE

.cseg
.org 0x0000
    RJMP RESET

.org PCI1addr
    RJMP ISR_PCINT1

.org OC0Aaddr
    RJMP ISR_TMR0


; REGISTROS DE TRABAJO

.def aux      = R16
.def aux2     = R17
.def aux3     = R18
.def aux4     = R19


; RESET

RESET:
    ; Stack
    LDI aux, LOW(RAMEND)
    OUT SPL, aux
    LDI aux, HIGH(RAMEND)
    OUT SPH, aux

    CLI

    
    ; PORTD: D2-D7 = a,b,c,d,e,f
    
    LDI aux, 0b11111100
    OUT DDRD, aux
    LDI aux, 0b11111100
    OUT PORTD, aux

    ;--------------------------------
    ; PORTB:
    ; PB0-PB3 = COM1-COM4
    ; PB4 = g
    ; PB5 = dp
    ;--------------------------------
    LDI aux, 0b00111111
    OUT DDRB, aux

    ; apagar comunes, g y dp
    LDI aux, 0b00110000
    OUT PORTB, aux
    CBI PORTB,0
    CBI PORTB,1
    CBI PORTB,2
    CBI PORTB,3

    ;--------------------------------
    ; PORTC
    ; PC4 = LED alarma
    ; PC5 = LED modo
    ; PC0-PC3 = botones con pull-up
    ;--------------------------------
    SBI DDRC, DDC4
    CBI PORTC, PC4

    SBI DDRC, DDC5
    CBI PORTC, PC5

    CBI DDRC, DDC0
    CBI DDRC, DDC1
    CBI DDRC, DDC2
    CBI DDRC, DDC3

    SBI PORTC, PORTC0
    SBI PORTC, PORTC1
    SBI PORTC, PORTC2
    SBI PORTC, PORTC3

    ;--------------------------------
    ; Variables iniciales
    ;--------------------------------
    LDI aux, 12
    STS hora, aux

    LDI aux, 34
    STS minuto, aux

    LDI aux, 0
    STS segundo, aux

    LDI aux, 28
    STS dia, aux

    LDI aux, 2
    STS mes, aux

    LDI aux, 6
    STS alarma_hora, aux

    LDI aux, 30
    STS alarma_minuto, aux

    LDI aux, 0
    STS flag_1s, aux
    STS selector_mux, aux
    STS tick_500ms, aux
    STS tick_1s, aux
    STS estado_dp, aux
    STS alarma_activa, aux
    STS modo, aux
    STS flags_botones, aux

    LDI aux, 1
    STS bloqueo_inicio, aux

    RCALL CARGAR_DISPLAY_SEGUN_MODO

    ;--------------------------------
    ; TIMER0 CTC
    ;--------------------------------
    LDI aux, (1<<WGM01)
    OUT TCCR0A, aux

    ; prescaler 1024
    LDI aux, (1<<CS02) | (1<<CS00)
    OUT TCCR0B, aux

    ; refresco rápido
    LDI aux, 30
    OUT OCR0A, aux

    ; habilitar compare match A
    LDI aux, (1<<OCIE0A)
    STS TIMSK0, aux

    ;--------------------------------
    ; PCINT1 para PC0-PC3
    ;--------------------------------
    LDI aux, (1<<PCINT8) | (1<<PCINT9) | (1<<PCINT10) | (1<<PCINT11)
    STS PCMSK1, aux

    ; limpiar bandera pendiente
    LDI aux, (1<<PCIF1)
    STS PCIFR, aux

    ; habilitar PCINT1
    LDI aux, (1<<PCIE1)
    STS PCICR, aux

    SEI


; LOOP PRINCIPAL

MAIN:
    
    ; ignorar botones durante arranque
    
    LDS aux, bloqueo_inicio
    CPI aux, 1
    BREQ REVISAR_RELOJ

    
    ; BOTON MODE
    
    LDS aux, flags_botones
    SBRS aux, 0
    RJMP REVISAR_UP

    ANDI aux, 0b11111110
    STS flags_botones, aux

    RCALL ANTIRREBOTE_BOTON
    SBIC PINC, PINC0
    RJMP REVISAR_UP

    RCALL CAMBIAR_MODO
    RCALL ESPERAR_SOLTAR_MODE

REVISAR_UP:
    
    ; BOTON UP
    
    LDS aux, flags_botones
    SBRS aux, 1
    RJMP REVISAR_DOWN

    ANDI aux, 0b11111101
    STS flags_botones, aux

    RCALL ANTIRREBOTE_BOTON
    SBIC PINC, PINC1
    RJMP REVISAR_DOWN

    RCALL MANEJAR_UP
    RCALL ESPERAR_SOLTAR_UP

REVISAR_DOWN:
    
    ; BOTON DOWN
    
    LDS aux, flags_botones
    SBRS aux, 2
    RJMP REVISAR_OK

    ANDI aux, 0b11111011
    STS flags_botones, aux

    RCALL ANTIRREBOTE_BOTON
    SBIC PINC, PINC2
    RJMP REVISAR_OK

    RCALL MANEJAR_DOWN
    RCALL ESPERAR_SOLTAR_DOWN

REVISAR_OK:
    
    ; BOTON OK
    
    LDS aux, flags_botones
    SBRS aux, 3
    RJMP REVISAR_RELOJ

    ANDI aux, 0b11110111
    STS flags_botones, aux

    RCALL ANTIRREBOTE_BOTON
    SBIC PINC, PINC3
    RJMP REVISAR_RELOJ

    RCALL MANEJAR_OK
    RCALL ESPERAR_SOLTAR_OK

REVISAR_RELOJ:
    LDS aux, flag_1s
    CPI aux, 1
    BRNE ACTUALIZAR_DISPLAY

    LDI aux, 0
    STS flag_1s, aux

    RCALL ACTUALIZAR_TIEMPO

ACTUALIZAR_DISPLAY:
    RCALL CARGAR_DISPLAY_SEGUN_MODO
    RCALL ACTUALIZAR_LED_MODO
    RJMP MAIN


; ISR PCINT1 - solo pone flags

ISR_PCINT1:
    IN   aux, SREG
    PUSH aux
    PUSH aux2

    LDS aux2, bloqueo_inicio
    CPI aux2, 1
    BREQ ISR_PCINT_FIN

    IN aux, PINC

    ; PC0 MODE
    SBRC aux, 0
    RJMP CHK_PC1
    LDS aux2, flags_botones
    ORI aux2, 0b00000001
    STS flags_botones, aux2

CHK_PC1:
    ; PC1 UP
    SBRC aux, 1
    RJMP CHK_PC2
    LDS aux2, flags_botones
    ORI aux2, 0b00000010
    STS flags_botones, aux2

CHK_PC2:
    ; PC2 DOWN
    SBRC aux, 2
    RJMP CHK_PC3
    LDS aux2, flags_botones
    ORI aux2, 0b00000100
    STS flags_botones, aux2

CHK_PC3:
    ; PC3 OK
    SBRC aux, 3
    RJMP ISR_PCINT_FIN
    LDS aux2, flags_botones
    ORI aux2, 0b00001000
    STS flags_botones, aux2

ISR_PCINT_FIN:
    POP  aux2
    POP  aux
    OUT  SREG, aux
    RETI


; ISR TIMER0

ISR_TMR0:
    IN   aux, SREG
    PUSH aux
    PUSH aux2
    PUSH aux3
    PUSH aux4

    RCALL REFRESCAR_DISPLAY

    
    ; 500 ms
    
    LDS aux, tick_500ms
    INC aux
    STS tick_500ms, aux

    CPI aux, 250
    BRNE REVISAR_1S

    LDI aux, 0
    STS tick_500ms, aux

    ; toggle estado_dp
    LDS aux2, estado_dp
    LDI aux3, 1
    EOR aux2, aux3
    STS estado_dp, aux2

    ; LED de alarma
    LDS aux, alarma_activa
    CPI aux, 0
    BREQ LED_ALARMA_OFF

    LDS aux2, estado_dp
    CPI aux2, 0
    BREQ LED_ALARMA_APAGAR

    SBI PORTC, PC4
    RJMP LED_ALARMA_DONE

LED_ALARMA_APAGAR:
    CBI PORTC, PC4
    RJMP LED_ALARMA_DONE

LED_ALARMA_OFF:
    CBI PORTC, PC4

LED_ALARMA_DONE:

REVISAR_1S:
    
    ; 1 segundo
    
    LDS aux, tick_1s
    INC aux
    STS tick_1s, aux

    CPI aux, 244
    BRLO ISR_FIN

    LDI aux, 0
    STS tick_1s, aux

    LDI aux, 1
    STS flag_1s, aux

    ; liberar botones despues del arranque
    LDI aux, 0
    STS bloqueo_inicio, aux

ISR_FIN:
    POP  aux4
    POP  aux3
    POP  aux2
    POP  aux
    OUT  SREG, aux
    RETI


; REFRESCAR DISPLAY

REFRESCAR_DISPLAY:
    ; apagar todos los dígitos
    CBI PORTB,0
    CBI PORTB,1
    CBI PORTB,2
    CBI PORTB,3

    ; apagar g y dp
    SBI PORTB,4
    SBI PORTB,5

    ; apagar a-f
    LDI aux2, 0b11111100
    OUT PORTD, aux2

    NOP
    NOP
    NOP

    LDS aux, selector_mux

    CPI aux, 0
    BREQ MOSTRAR_D1

    CPI aux, 1
    BREQ MOSTRAR_D2

    CPI aux, 2
    BREQ MOSTRAR_D3

    RJMP MOSTRAR_D4

MOSTRAR_D1:
    LDS aux, digito1
    RCALL CARGAR_NUMERO
    SBI PORTB,5
    SBI PORTB,0

    LDI aux, 1
    STS selector_mux, aux
    RET

MOSTRAR_D2:
    LDS aux, digito2
    RCALL CARGAR_NUMERO

    ; DP segun modo
    LDS aux2, modo
    CPI aux2, 2
    BRLO DP_NORMAL

    ; en configuracion: DP fijo ON
    CBI PORTB,5
    RJMP FIN_DP_D2

DP_NORMAL:
    LDS aux2, estado_dp
    CPI aux2, 0
    BREQ DP_OFF_D2

    CBI PORTB,5
    RJMP FIN_DP_D2

DP_OFF_D2:
    SBI PORTB,5

FIN_DP_D2:
    SBI PORTB,1

    LDI aux, 2
    STS selector_mux, aux
    RET

MOSTRAR_D3:
    LDS aux, digito3
    RCALL CARGAR_NUMERO
    SBI PORTB,5
    SBI PORTB,2

    LDI aux, 3
    STS selector_mux, aux
    RET

MOSTRAR_D4:
    LDS aux, digito4
    RCALL CARGAR_NUMERO
    SBI PORTB,5
    SBI PORTB,3

    LDI aux, 0
    STS selector_mux, aux
    RET


; CARGAR_NUMERO
; entrada: aux = 0..9

CARGAR_NUMERO:
    CPI aux, 0
    BREQ NUM_0
    CPI aux, 1
    BREQ NUM_1
    CPI aux, 2
    BREQ NUM_2
    CPI aux, 3
    BREQ NUM_3
    CPI aux, 4
    BREQ NUM_4
    CPI aux, 5
    BREQ NUM_5
    CPI aux, 6
    BREQ NUM_6
    CPI aux, 7
    BREQ NUM_7
    CPI aux, 8
    BREQ NUM_8
    CPI aux, 9
    BREQ NUM_9
    RET

NUM_0:
    LDI aux2, 0b00000000
    OUT PORTD, aux2
    SBI PORTB,4
    RET

NUM_1:
    LDI aux2, 0b11100100
    OUT PORTD, aux2
    SBI PORTB,4
    RET

NUM_2:
    LDI aux2, 0b10010000
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_3:
    LDI aux2, 0b11000000
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_4:
    LDI aux2, 0b01100100
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_5:
    LDI aux2, 0b01001000
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_6:
    LDI aux2, 0b00001000
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_7:
    LDI aux2, 0b11100000
    OUT PORTD, aux2
    SBI PORTB,4
    RET

NUM_8:
    LDI aux2, 0b00000000
    OUT PORTD, aux2
    CBI PORTB,4
    RET

NUM_9:
    LDI aux2, 0b01000000
    OUT PORTD, aux2
    CBI PORTB,4
    RET


; ACTUALIZAR_TIEMPO

ACTUALIZAR_TIEMPO:
    ; segundo++
    LDS aux, segundo
    INC aux
    STS segundo, aux

    ; disparar alarma al inicio del minuto
    CPI aux, 1
    BRNE CONT_SEG

    LDS aux2, hora
    LDS aux3, alarma_hora
    CP  aux2, aux3
    BRNE CONT_SEG

    LDS aux2, minuto
    LDS aux3, alarma_minuto
    CP  aux2, aux3
    BRNE CONT_SEG

    LDI aux2, 1
    STS alarma_activa, aux2

CONT_SEG:
    CPI aux, 60
    BRLO FIN_TIEMPO

    ; segundo = 0
    LDI aux, 0
    STS segundo, aux

    ; minuto++
    LDS aux, minuto
    INC aux
    STS minuto, aux

    CPI aux, 60
    BRLO FIN_TIEMPO

    ; minuto = 0
    LDI aux, 0
    STS minuto, aux

    ; hora++
    LDS aux, hora
    INC aux
    STS hora, aux

    CPI aux, 24
    BRLO FIN_TIEMPO

    ; hora = 0 y avanzar fecha
    LDI aux, 0
    STS hora, aux
    RCALL INCREMENTAR_FECHA

FIN_TIEMPO:
    RET


; INCREMENTAR_FECHA

INCREMENTAR_FECHA:
    LDS aux, dia
    INC aux
    STS dia, aux

    ; obtener maximo del mes actual
    LDS aux, mes
    RCALL OBTENER_MAX_DIAS   ; salida aux2 = max dias

    LDS aux, dia
    CP  aux, aux2
    BREQ FECHA_OK_IGUAL
    BRLO FECHA_FIN

    ; si dia > max -> 1 y mes++
    LDI aux, 1
    STS dia, aux

    LDS aux, mes
    INC aux
    CPI aux, 13
    BRLO GUARDAR_MES

    LDI aux, 1

GUARDAR_MES:
    STS mes, aux
    RJMP FECHA_FIN

FECHA_OK_IGUAL:
FECHA_FIN:
    RET


; OBTENER_MAX_DIAS
; entrada aux = mes
; salida aux2 = max dias

OBTENER_MAX_DIAS:
    CPI aux, 2
    BREQ MES_28

    CPI aux, 4
    BREQ MES_30
    CPI aux, 6
    BREQ MES_30
    CPI aux, 9
    BREQ MES_30
    CPI aux, 11
    BREQ MES_30

    LDI aux2, 31
    RET

MES_30:
    LDI aux2, 30
    RET

MES_28:
    LDI aux2, 28
    RET


; SEPARAR_2_DIG
; entrada aux
; salida aux2 = decenas, aux3 = unidades

SEPARAR_2_DIG:
    LDI aux2, 0
DIV10_LOOP:
    CPI aux, 10
    BRLO DIV10_FIN
    SUBI aux, 10
    INC aux2
    RJMP DIV10_LOOP
DIV10_FIN:
    MOV aux3, aux
    RET


; CARGAR_DISPLAY_SEGUN_MODO

CARGAR_DISPLAY_SEGUN_MODO:
    LDS aux, modo

    CPI aux, 0
    BREQ DISP_HORA

    CPI aux, 1
    BREQ DISP_FECHA

    CPI aux, 2
    BREQ DISP_HORA

    CPI aux, 3
    BREQ DISP_HORA

    CPI aux, 4
    BREQ DISP_FECHA

    CPI aux, 5
    BREQ DISP_FECHA

    RJMP DISP_ALARMA

DISP_HORA:
    ; hora -> digito1,digito2
    LDS aux, hora
    RCALL SEPARAR_2_DIG
    STS digito1, aux2
    STS digito2, aux3

    ; minuto -> digito3,digito4
    LDS aux, minuto
    RCALL SEPARAR_2_DIG
    STS digito3, aux2
    STS digito4, aux3
    RET

DISP_FECHA:
    ; dia -> digito1,digito2
    LDS aux, dia
    RCALL SEPARAR_2_DIG
    STS digito1, aux2
    STS digito2, aux3

    ; mes -> digito3,digito4
    LDS aux, mes
    RCALL SEPARAR_2_DIG
    STS digito3, aux2
    STS digito4, aux3
    RET

DISP_ALARMA:
    ; alarma_hora -> digito1,digito2
    LDS aux, alarma_hora
    RCALL SEPARAR_2_DIG
    STS digito1, aux2
    STS digito2, aux3

    ; alarma_minuto -> digito3,digito4
    LDS aux, alarma_minuto
    RCALL SEPARAR_2_DIG
    STS digito3, aux2
    STS digito4, aux3
    RET


; CAMBIAR_MODO ;==================================================== 

CAMBIAR_MODO:
    LDS aux, modo
    INC aux
    CPI aux, 8
    BRLO GUARDAR_MODO

    LDI aux, 0

GUARDAR_MODO:
    STS modo, aux
    RET


; MANEJAR_UP

MANEJAR_UP:
    LDS aux, modo

    CPI aux, 2
    BRNE MU_CHK3
    RJMP UP_HORA

MU_CHK3:
    CPI aux, 3
    BRNE MU_CHK4
    RJMP UP_MINUTO

MU_CHK4:
    CPI aux, 4
    BRNE MU_CHK5
    RJMP UP_DIA

MU_CHK5:
    CPI aux, 5
    BRNE MU_CHK6
    RJMP UP_MES

MU_CHK6:
    CPI aux, 6
    BRNE MU_CHK7
    RJMP UP_ALARMA_HORA

MU_CHK7:
    CPI aux, 7
    BRNE MU_FIN
    RJMP UP_ALARMA_MINUTO

MU_FIN:
    RET

UP_HORA:
    LDS aux, hora
    INC aux
    CPI aux, 24
    BRLO SAVE_UP_HORA
    LDI aux, 0
SAVE_UP_HORA:
    STS hora, aux
    RET

UP_MINUTO:
    LDS aux, minuto
    INC aux
    CPI aux, 60
    BRLO SAVE_UP_MIN
    LDI aux, 0
SAVE_UP_MIN:
    STS minuto, aux
    RET

UP_DIA:
    LDS aux, mes
    RCALL OBTENER_MAX_DIAS
    LDS aux, dia
    INC aux
    CP  aux, aux2
    BREQ SAVE_UP_DIA_IGUAL
    BRLO SAVE_UP_DIA
    LDI aux, 1
    RJMP SAVE_UP_DIA
SAVE_UP_DIA_IGUAL:
SAVE_UP_DIA:
    STS dia, aux
    RET

UP_MES:
    LDS aux, mes
    INC aux
    CPI aux, 13
    BRLO SAVE_UP_MES
    LDI aux, 1
SAVE_UP_MES:
    STS mes, aux

    LDS aux, mes
    RCALL OBTENER_MAX_DIAS
    LDS aux, dia
    CP  aux, aux2
    BRLO UP_MES_FIN
    BREQ UP_MES_FIN
    STS dia, aux2
UP_MES_FIN:
    RET

UP_ALARMA_HORA:
    LDS aux, alarma_hora
    INC aux
    CPI aux, 24
    BRLO SAVE_UP_AH
    LDI aux, 0
SAVE_UP_AH:
    STS alarma_hora, aux
    RET

UP_ALARMA_MINUTO:
    LDS aux, alarma_minuto
    INC aux
    CPI aux, 60
    BRLO SAVE_UP_AM
    LDI aux, 0
SAVE_UP_AM:
    STS alarma_minuto, aux
    RET


; MANEJAR_DOWN

MANEJAR_DOWN:
    LDS aux, modo

    CPI aux, 2
    BRNE MD_CHK3
    RJMP DOWN_HORA

MD_CHK3:
    CPI aux, 3
    BRNE MD_CHK4
    RJMP DOWN_MINUTO

MD_CHK4:
    CPI aux, 4
    BRNE MD_CHK5
    RJMP DOWN_DIA

MD_CHK5:
    CPI aux, 5
    BRNE MD_CHK6
    RJMP DOWN_MES

MD_CHK6:
    CPI aux, 6
    BRNE MD_CHK7
    RJMP DOWN_ALARMA_HORA

MD_CHK7:
    CPI aux, 7
    BRNE MD_FIN
    RJMP DOWN_ALARMA_MINUTO

MD_FIN:
    RET

DOWN_HORA:
    LDS aux, hora
    CPI aux, 0
    BRNE DEC_HORA
    LDI aux, 23
    STS hora, aux
    RET

DEC_HORA:
    DEC aux
    STS hora, aux
    RET

DOWN_MINUTO:
    LDS aux, minuto
    CPI aux, 0
    BRNE DEC_MIN
    LDI aux, 59
    STS minuto, aux
    RET

DEC_MIN:
    DEC aux
    STS minuto, aux
    RET

DOWN_DIA:
    LDS aux, dia
    CPI aux, 1
    BRNE DEC_DIA

    LDS aux, mes
    RCALL OBTENER_MAX_DIAS
    STS dia, aux2
    RET

DEC_DIA:
    DEC aux
    STS dia, aux
    RET

DOWN_MES:
    LDS aux, mes
    CPI aux, 1
    BRNE DEC_MES
    LDI aux, 12
    STS mes, aux
    RJMP AJUSTAR_DIA_DOWN_MES

DEC_MES:
    DEC aux
    STS mes, aux

AJUSTAR_DIA_DOWN_MES:
    LDS aux, mes
    RCALL OBTENER_MAX_DIAS
    LDS aux, dia
    CP  aux, aux2
    BRLO DOWN_MES_FIN
    BREQ DOWN_MES_FIN
    STS dia, aux2
DOWN_MES_FIN:
    RET

DOWN_ALARMA_HORA:
    LDS aux, alarma_hora
    CPI aux, 0
    BRNE DEC_AH
    LDI aux, 23
    STS alarma_hora, aux
    RET

DEC_AH:
    DEC aux
    STS alarma_hora, aux
    RET

DOWN_ALARMA_MINUTO:
    LDS aux, alarma_minuto
    CPI aux, 0
    BRNE DEC_AM
    LDI aux, 59
    STS alarma_minuto, aux
    RET

DEC_AM:
    DEC aux
    STS alarma_minuto, aux
    RET


; MANEJAR_OK

MANEJAR_OK:
    ; apagar alarma si está activa
    LDI aux, 0
    STS alarma_activa, aux

    ; si está en config, volver al modo 0
    LDS aux, modo
    CPI aux, 2
    BRLO HANDLE_OK_FIN

    LDI aux, 0
    STS modo, aux

HANDLE_OK_FIN:
    RET


; ACTUALIZAR_LED_MODO
; PC5 ON en modos 2..7

ACTUALIZAR_LED_MODO:
    LDS aux, modo
    CPI aux, 2
    BRLO LED_MODO_OFF

    SBI PORTC, PC5
    RET

LED_MODO_OFF:
    CBI PORTC, PC5
    RET


; ANTIRREBOTE_BOTON

ANTIRREBOTE_BOTON:
    LDI aux, 40
ARB1:
    LDI aux2, 255
ARB2:
    DEC aux2
    BRNE ARB2
    DEC aux
    BRNE ARB1
    RET


; ESPERAR SOLTAR

ESPERAR_SOLTAR_MODE:
WAIT_REL_MODE:
    SBIS PINC, PINC0
    RJMP WAIT_REL_MODE
    RCALL ANTIRREBOTE_BOTON
    RET

ESPERAR_SOLTAR_UP:
WAIT_REL_UP:
    SBIS PINC, PINC1
    RJMP WAIT_REL_UP
    RCALL ANTIRREBOTE_BOTON
    RET

ESPERAR_SOLTAR_DOWN:
WAIT_REL_DOWN:
    SBIS PINC, PINC2
    RJMP WAIT_REL_DOWN
    RCALL ANTIRREBOTE_BOTON
    RET

ESPERAR_SOLTAR_OK:
WAIT_REL_OK:
    SBIS PINC, PINC3
    RJMP WAIT_REL_OK
    RCALL ANTIRREBOTE_BOTON
    RET