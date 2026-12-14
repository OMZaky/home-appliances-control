// gpio digital i/o driver header
#ifndef DIO_H_
#define DIO_H_

#include <stdint.h>

#define PORTA       0
#define PORTB       1
#define PORTC       2
#define PORTD       3
#define PORTE       4
#define PORTF       5

#define PIN0        0
#define PIN1        1
#define PIN2        2
#define PIN3        3
#define PIN4        4
#define PIN5        5
#define PIN6        6
#define PIN7        7

#define INPUT       0
#define OUTPUT      1

#define LOW         0
#define HIGH        1

#define ENABLE      1
#define DISABLE     0

void DIO_Init(uint8_t port, uint8_t pin, uint8_t direction);
void DIO_WritePin(uint8_t port, uint8_t pin, uint8_t value);
uint8_t DIO_ReadPin(uint8_t port, uint8_t pin);
void DIO_TogglePin(uint8_t port, uint8_t pin);
void DIO_SetPUR(uint8_t port, uint8_t pin, uint8_t enable);
void DIO_SetPDR(uint8_t port, uint8_t pin, uint8_t enable);

#endif
