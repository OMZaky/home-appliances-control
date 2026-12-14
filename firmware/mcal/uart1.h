// uart1 driver header for hc-05 bluetooth
#ifndef UART1_H_
#define UART1_H_

#include <stdint.h>

#define UART1_RX_BUFFER_SIZE    64

void UART1_Init(void);
void UART1_SendChar(char data);
void UART1_SendString(const char *str);
uint8_t UART1_IsDataAvailable(void);
char UART1_ReadChar(void);
void UART1_Handler(void);

#endif
