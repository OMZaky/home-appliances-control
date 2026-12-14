// systick 1 ms timer and 1 s flag
#include "systick.h"
#include "tm4c123gh6pm.h"

static volatile uint32_t msTicks = 0;
static volatile uint8_t secondFlag = 0;

void SysTick_Init(void)
{
    // reload every 16000 cycles for 1 ms at 16 mhz
    NVIC_ST_CTRL_R = 0;
    NVIC_ST_RELOAD_R = SYSTICK_RELOAD_1MS - 1;
    NVIC_ST_CURRENT_R = 0;
    NVIC_ST_CTRL_R = 0x07;
}

void SystickHandler(void)
{
    msTicks++;
    if ((msTicks % 1000) == 0)
    {
        secondFlag = 1;
    }
}

uint32_t Millis(void)
{
    return msTicks;
}

uint8_t SysTick_SecondElapsed(void)
{
    if (secondFlag)
    {
        secondFlag = 0;
        return 1;
    }
    return 0;
}
