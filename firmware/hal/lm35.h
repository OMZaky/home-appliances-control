// lm35 temperature sensor header
#ifndef LM35_H_
#define LM35_H_

#include <stdint.h>

#define LM35_ADC_CHANNEL    0
#define LM35_SAMPLES        16

void LM35_Init(void);
int16_t LM35_ReadTenths(void);

#endif
