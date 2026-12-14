// magnetic door reed switch header
#ifndef DOOR_H_
#define DOOR_H_

#include <stdint.h>
#include "dio.h"

#define DOOR_PORT           PORTA
#define DOOR_PIN            PIN4

#define DOOR_CLOSED         0
#define DOOR_OPEN           1

#define DOOR_DEBOUNCE_MS    50

void Door_Init(void);
uint8_t Door_Update(uint32_t nowMs);
uint8_t Door_GetState(void);
void GPIOPortA_Handler(void);

#endif
