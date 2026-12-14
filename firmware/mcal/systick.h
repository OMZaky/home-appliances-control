// systick 1 ms timer header
#ifndef SYSTICK_H_
#define SYSTICK_H_

#include <stdint.h>

#define SYSTICK_RELOAD_1MS  16000

void SysTick_Init(void);
uint32_t Millis(void);
uint8_t SysTick_SecondElapsed(void);
void SystickHandler(void);

#endif
