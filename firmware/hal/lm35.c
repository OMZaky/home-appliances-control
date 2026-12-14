// lm35 temperature sensor driver
#include "lm35.h"
#include "adc.h"

void LM35_Init(void)
{
    ADC_Init(LM35_ADC_CHANNEL);
}

int16_t LM35_ReadTenths(void)
{
    uint32_t sum = 0;
    uint8_t i;

    // average multiple samples to smooth noise
    for (i = 0; i < LM35_SAMPLES; i++)
    {
        sum += ADC_Read();
    }

    // 10 mv per degree c means millivolts equal tenths of a degree
    return (int16_t)ADC_ToMillivolts((uint16_t)(sum / LM35_SAMPLES));
}
