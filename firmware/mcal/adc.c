// adc0 sequencer 3 driver
#include "adc.h"
#include "tm4c123gh6pm.h"

void ADC_Init(uint8_t channel)
{
    volatile uint32_t delay;

    // enable adc0 and port e clocks
    SYSCTL_RCGCADC_R |= 0x01;
    delay = SYSCTL_RCGCADC_R;
    SYSCTL_RCGCGPIO_R |= 0x10;
    delay = SYSCTL_RCGCGPIO_R;
    (void)delay;

    // set pe3 as analog input
    GPIO_PORTE_DIR_R &= ~0x08;
    GPIO_PORTE_AFSEL_R |= 0x08;
    GPIO_PORTE_DEN_R &= ~0x08;
    GPIO_PORTE_AMSEL_R |= 0x08;

    // configure sample sequencer 3 for software trigger
    ADC0_ACTSS_R &= ~0x08;
    ADC0_EMUX_R &= ~0xF000;
    ADC0_SSMUX3_R = (channel & 0x0F);
    ADC0_SSCTL3_R = 0x06;
    ADC0_SAC_R = 0x00;
    ADC0_CTL_R &= ~0x01;
    ADC0_ACTSS_R |= 0x08;
}

uint16_t ADC_Read(void)
{
    uint16_t result;
    volatile uint32_t delay;

    ADC0_PSSI_R = 0x08;
    while ((ADC0_RIS_R & 0x08) == 0) {}
    result = (uint16_t)(ADC0_SSFIFO3_R & 0xFFF);
    ADC0_ISC_R = 0x08;

    for (delay = 0; delay < 10; delay++) {}
    return result;
}

uint32_t ADC_ToMillivolts(uint16_t adcValue)
{
    // convert 12-bit reading using 3.3v reference with rounding
    return ((uint32_t)adcValue * 3300UL + 2047UL) / 4095UL;
}
