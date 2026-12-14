// 2-channel relay module header
#ifndef RELAY_H_
#define RELAY_H_

#include <stdint.h>
#include "dio.h"

#define RELAY_LAMP          0
#define RELAY_PLUG          1

#define RELAY_PORT          PORTA
#define RELAY_LAMP_PIN      PIN2
#define RELAY_PLUG_PIN      PIN3

// change to high if your relay module is active-high
#define RELAY_ACTIVE_LEVEL  LOW

#define RELAY_OFF           0
#define RELAY_ON            1

void Relay_Init(void);
void Relay_Set(uint8_t relay, uint8_t state);
uint8_t Relay_Get(uint8_t relay);

#endif
