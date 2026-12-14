// magnetic door switch driver with 50 ms debounce
#include "door.h"
#include "systick.h"
#include "tm4c123gh6pm.h"

#define PA4_BIT     (1UL << 4)

static volatile uint8_t edgeSeen = 0;
static volatile uint32_t lastEdgeMs = 0;
static uint8_t stableState = DOOR_CLOSED;

void Door_Init(void)
{
    volatile uint32_t i;

    // set pa4 as input with internal pull-up
    DIO_Init(DOOR_PORT, DOOR_PIN, INPUT);
    DIO_SetPUR(DOOR_PORT, DOOR_PIN, ENABLE);
    for (i = 0; i < 100; i++) {}

    // trigger interrupt on both rising and falling edges
    GPIO_PORTA_IS_R &= ~PA4_BIT;
    GPIO_PORTA_IBE_R |= PA4_BIT;
    GPIO_PORTA_ICR_R = PA4_BIT;
    GPIO_PORTA_IM_R |= PA4_BIT;
    NVIC_EN0_R |= (1UL << 0);

    stableState = DIO_ReadPin(DOOR_PORT, DOOR_PIN);
}

void GPIOPortA_Handler(void)
{
    GPIO_PORTA_ICR_R = PA4_BIT;
    lastEdgeMs = Millis();
    edgeSeen = 1;
}

uint8_t Door_Update(uint32_t nowMs)
{
    uint8_t raw;

    if (edgeSeen && ((nowMs - lastEdgeMs) >= DOOR_DEBOUNCE_MS))
    {
        edgeSeen = 0;
        raw = DIO_ReadPin(DOOR_PORT, DOOR_PIN);
        if (raw != stableState)
        {
            stableState = raw;
            return 1;
        }
    }
    return 0;
}

uint8_t Door_GetState(void)
{
    return (stableState == HIGH) ? DOOR_OPEN : DOOR_CLOSED;
}
