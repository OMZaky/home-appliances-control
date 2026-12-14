// adc0 driver header for tm4c123
#ifndef ADC_H_
#define ADC_H_

#include <stdint.h>

#define ADC_CHANNEL_0   0
#define ADC_MAX_VALUE   4095

void ADC_Init(uint8_t channel);
uint16_t ADC_Read(void);
uint32_t ADC_ToMillivolts(uint16_t adcValue);

#endif
