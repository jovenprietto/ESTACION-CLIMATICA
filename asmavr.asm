
;* Lector del Sensor DHT22/AM2302 para ATmega328P
;* Objetivo: ATmega328P @ 16MHz (Arduino Nano/UNO)
;*
;* Lee Temp/Humedad y lo envía a la UART como "TEMP HUM"
;* Conexiones:
;* - Dato DHT22 -> D9 (PB1)

.device atmega328p

;--- Constantes y Definiciones
.equ F_CPU      = 16000000
.equ BAUD_RATE  = 9600
.equ UBRR_VAL   = F_CPU / (16 * BAUD_RATE) - 1

.equ DHT_PORT   = PORTB
.equ DHT_DDR    = DDRB
.equ DHT_PIN    = PINB
.equ DHT_BIT    = 1          ; El Pin D9 de Arduino es PB1

;--- Alias de Registros
.def tmp        = r16
.def ctr1       = r17
.def ctr2       = r18
.def byte_val   = r24
.def data_hi    = r25

;--- Buffer de Datos en SRAM
.dseg
.org 0x0100
dht_buffer: .byte 5          ; Buffer de 5 bytes para los datos del sensor

;--- Macros de Ayuda (común en algunos estilos)
.macro ldi_
    ldi @1, @0
.endm
.macro sbi_
    sbi @0, @1
.endm
.macro cbi_
    cbi @0, @1
.endm

;--- Vectores de Interrupción (solo se usa el de reset)
.cseg
.org 0x0000
    rjmp _start         ; Vector de Reset


;* Programa Principal

_start:
    ldi_ high(RAMEND), tmp
    out SPH, tmp
    ldi_ low(RAMEND), tmp
    out SPL, tmp        ; Inicializar el Puntero de Pila (Stack Pointer)

    rcall _usart_init   ; Inicializar UART

_main_loop:
    rcall _delay_1s     ; Según la hoja de datos, esperar >1s entre lecturas

    rcall _read_dht22   ; Intentar leer el sensor
    brcs _dht_error     ; Saltar si el Acarreo está activo (error)

    ; --- Lectura exitosa, procesar e imprimir datos ---
    ; El dato del DHT22 es de 16 bits, y su valor es 10 veces el valor real.
    ; Necesitamos dividir por 10 para obtener la parte entera.
    
    ; 1. Imprimir Humedad (Bytes 0 y 1)
    lds data_hi, dht_buffer + 0
    lds byte_val, dht_buffer + 1
    rcall _div16_by_10
    rcall _print_dec    ; byte_val ahora contiene la parte entera

    ; 2. Imprimir Separador
    ldi_ ' ', byte_val
    rcall _usart_putc

    ; 3. Imprimir Temperatura (Bytes 2 y 3)
    lds data_hi, dht_buffer + 2
    lds byte_val, dht_buffer + 3
    ; Ignoramos el bit de signo (bit 15) como en el ejemplo en C
    andi data_hi, 0x7F 
    rcall _div16_by_10
    rcall _print_dec

    rcall _print_newline
    rjmp _main_loop

_dht_error:
    ldi ZL, low(error_str * 2) ; Cargar mensaje de error desde PROGMEM
    ldi ZH, high(error_str * 2)
    rcall _usart_puts_P
    rjmp _main_loop


;* Subrutina de Comunicación con DHT22
;* Retorna: Acarreo=1 en error, Acarreo=0 si fue exitoso

_read_dht22:
    ; --- Señal de Inicio del MCU ---
    sbi_ DHT_DDR, DHT_BIT    ; Configurar pin como salida
    cbi_ DHT_PORT, DHT_BIT   ; Poner pin en bajo
    ldi_ 2, tmp             ; Esperar ~2ms
    rcall _delay_ms
    sbi_ DHT_PORT, DHT_BIT   ; Poner pin en alto
    ldi_ 30, tmp            ; Esperar 30us
    rcall _delay_us
    cbi_ DHT_DDR, DHT_BIT    ; Configurar pin como entrada
    sbi_ DHT_PORT, DHT_BIT   ; Habilitar pull-up interno

    ; --- Esperar la Respuesta del DHT22 ---
    ldi_ 250, ctr1          ; Contador para timeout
_wait_dht_low:
    sbic DHT_PIN, DHT_BIT   ; Saltar si el pin está alto (esperando a que baje)
    rjmp _got_dht_low
    dec ctr1
    brne _wait_dht_low
    rjmp _timeout_err

_got_dht_low:
    ldi_ 250, ctr1
_wait_dht_high:
    sbis DHT_PIN, DHT_BIT   ; Saltar si el pin está bajo (esperando a que suba)
    rjmp _got_dht_high
    dec ctr1
    brne _wait_dht_high
    rjmp _timeout_err
_got_dht_high:

    ; --- Leer los 40 bits de datos ---
    ldi XL, low(dht_buffer)
    ldi XH, high(dht_buffer)
    ldi ctr2, 40            ; 40 bits a leer
_read_bit_loop:
    push r24
    ; Esperar a que el pin baje (inicio del bit)
    ldi_ 250, ctr1
_wait_bit_low:
    sbic DHT_PIN, DHT_BIT
    rjmp _bit_is_low
    dec ctr1
    brne _wait_bit_low
    pop r24
    rjmp _timeout_err
_bit_is_low:

    ; Esperar a que el pin suba (parte de datos del bit)
    ldi_ 250, ctr1
_wait_bit_high:
    sbis DHT_PIN, DHT_BIT
    rjmp _bit_is_high
    dec ctr1
    brne _wait_bit_high
    pop r24
    rjmp _timeout_err
_bit_is_high:
    
    ; Distinguir entre '0' y '1' basado en la duración del pulso alto
    ; '0' es ~27us, '1' es ~70us. Verificamos después de ~45us.
    ldi_ 45, tmp
    rcall _delay_us
    
    clc                     ; Asumir que el bit es 0
    sbic DHT_PIN, DHT_BIT   ; Si el pin AÚN está alto, es un 1
    sec                     ; Activar acarreo si el bit es 1

    ; Desplazar el bit dentro del buffer de 40 bits (5 bytes)
    rol r20
    rol r21
    rol r22
    rol r23
    rol r24
    
    pop r24
    dec ctr2
    brne _read_bit_loop

    st X+, r20
    st X+, r21
    st X+, r22
    st X+, r23
    st X, r24

    ; --- Verificar Checksum ---
    lds r20, dht_buffer
    lds r21, dht_buffer+1
    lds r22, dht_buffer+2
    lds r23, dht_buffer+3
    lds r24, dht_buffer+4 ; byte de checksum
    add r20, r21
    add r20, r22
    add r20, r23
    cp r20, r24
    brne _checksum_err

    clc     ; Éxito
    ret
_checksum_err:
_timeout_err:
    sec     ; Error
    ret


;* Subrutinas Matemáticas y de Impresión

_div16_by_10:
    ; Divide r25:r24 entre 10. Resultado en r25:r24. Residuo descartado.
    clr r17                 ; Limpiar residuo
    ldi r18, 16             ; Iterar 16 veces para 16 bits
div_loop:
    rol byte_val            ; Desplazar dividendo a la izquierda
    rol data_hi
    rol r17                 ; Desplazar residuo a la izquierda
    subi r17, 10            ; Restar 10 del residuo
    brcs div_skip           ; Si el acarreo se activa, el resultado fue negativo
    rol byte_val            ; Activar el LSB del resultado
    rjmp div_cont
div_skip:
    adc r17, r16            ; Sumar de vuelta 10 (r16 es 0) + acarreo
div_cont:
    dec r18
    brne div_loop
    ret

_print_dec: ; Imprime el valor de 8 bits en byte_val como decimal
    clr tmp
    cpi byte_val, 100
    brlo _pd_tens
_pd_hundreds:
    inc tmp
    subi byte_val, 100
    cpi byte_val, 100
    brsh _pd_hundreds
    push byte_val
    mov byte_val, tmp
    subi byte_val, -'0'
    rcall _usart_putc
    pop byte_val
_pd_tens:
    clr tmp
    cpi byte_val, 10
    brlo _pd_units
_pd_tens_loop:
    inc tmp
    subi byte_val, 10
    cpi byte_val, 10
    brsh _pd_tens_loop
    push byte_val
    mov byte_val, tmp
    subi byte_val, -'0'
    rcall _usart_putc
    pop byte_val
_pd_units:
    subi byte_val, -'0'
    rcall _usart_putc
    ret


;* Subrutinas de UART

_usart_init:
    sts UBRR0H, high(UBRR_VAL)
    sts UBRR0L, low(UBRR_VAL)
    sbi_ UCSR0B, TXEN0
    ldi_ (1<<UCSZ01)|(1<<UCSZ00), tmp
    sts UCSR0C, tmp
    ret

_usart_putc: ; Transmitir el byte en byte_val
    sbds UCSR0A, UDRE0
    rjmp .-2
    sts UDR0, byte_val
    ret

_usart_puts_P: ; Transmitir cadena (terminada en null) desde PROGMEM
    lpm tmp, Z+
    tst tmp
    breq _usart_puts_P_done
    mov byte_val, tmp
    rcall _usart_putc
    rjmp _usart_puts_P
_usart_puts_P_done:
    ret
    
_print_newline:
    ldi_ '\r', byte_val
    rcall _usart_putc
    ldi_ '\n', byte_val
    rcall _usart_putc
    ret


;* Subrutinas de Retardo

_delay_1s:
    ldi ctr1, 10
_d1s_l1:
    ldi ctr2, 50
_d1s_l2:
    ldi_ 2, tmp ; 2 ms
    rcall _delay_ms
    dec ctr2
    brne _d1s_l2
    dec ctr1
    brne _d1s_l1
    ret

_delay_ms: ; Retardo de tmp * 1ms
_dms_l1:
    push tmp
    ldi_ 4, tmp
_dms_l2:
    ldi_ 250, ctr1
_dms_l3:
    dec ctr1
    brne _dms_l3
    dec tmp
    brne _dms_l2
    pop tmp
    dec tmp
    brne _dms_l1
    ret

_delay_us: ; Retardo de tmp * 1us
    nop
_dus_l1:
    nop
    nop
    dec tmp
    brne _dus_l1
    ret

