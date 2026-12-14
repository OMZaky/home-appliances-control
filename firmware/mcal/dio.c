// gpio digital i/o driver
#include "dio.h"
#include "tm4c123gh6pm.h"

#define GPIO_LOCK_KEY   0x4C4F434BUL

static volatile uint32_t *GetDataReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_DATA_R;
        case PORTB: return &GPIO_PORTB_DATA_R;
        case PORTC: return &GPIO_PORTC_DATA_R;
        case PORTD: return &GPIO_PORTD_DATA_R;
        case PORTE: return &GPIO_PORTE_DATA_R;
        default:    return &GPIO_PORTF_DATA_R;
    }
}

static volatile uint32_t *GetDirReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_DIR_R;
        case PORTB: return &GPIO_PORTB_DIR_R;
        case PORTC: return &GPIO_PORTC_DIR_R;
        case PORTD: return &GPIO_PORTD_DIR_R;
        case PORTE: return &GPIO_PORTE_DIR_R;
        default:    return &GPIO_PORTF_DIR_R;
    }
}

static volatile uint32_t *GetDenReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_DEN_R;
        case PORTB: return &GPIO_PORTB_DEN_R;
        case PORTC: return &GPIO_PORTC_DEN_R;
        case PORTD: return &GPIO_PORTD_DEN_R;
        case PORTE: return &GPIO_PORTE_DEN_R;
        default:    return &GPIO_PORTF_DEN_R;
    }
}

static volatile uint32_t *GetAfselReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_AFSEL_R;
        case PORTB: return &GPIO_PORTB_AFSEL_R;
        case PORTC: return &GPIO_PORTC_AFSEL_R;
        case PORTD: return &GPIO_PORTD_AFSEL_R;
        case PORTE: return &GPIO_PORTE_AFSEL_R;
        default:    return &GPIO_PORTF_AFSEL_R;
    }
}

static volatile uint32_t *GetAmselReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_AMSEL_R;
        case PORTB: return &GPIO_PORTB_AMSEL_R;
        case PORTC: return &GPIO_PORTC_AMSEL_R;
        case PORTD: return &GPIO_PORTD_AMSEL_R;
        case PORTE: return &GPIO_PORTE_AMSEL_R;
        default:    return &GPIO_PORTF_AMSEL_R;
    }
}

static volatile uint32_t *GetPurReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_PUR_R;
        case PORTB: return &GPIO_PORTB_PUR_R;
        case PORTC: return &GPIO_PORTC_PUR_R;
        case PORTD: return &GPIO_PORTD_PUR_R;
        case PORTE: return &GPIO_PORTE_PUR_R;
        default:    return &GPIO_PORTF_PUR_R;
    }
}

static volatile uint32_t *GetPdrReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_PDR_R;
        case PORTB: return &GPIO_PORTB_PDR_R;
        case PORTC: return &GPIO_PORTC_PDR_R;
        case PORTD: return &GPIO_PORTD_PDR_R;
        case PORTE: return &GPIO_PORTE_PDR_R;
        default:    return &GPIO_PORTF_PDR_R;
    }
}

static volatile uint32_t *GetLockReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_LOCK_R;
        case PORTB: return &GPIO_PORTB_LOCK_R;
        case PORTC: return &GPIO_PORTC_LOCK_R;
        case PORTD: return &GPIO_PORTD_LOCK_R;
        case PORTE: return &GPIO_PORTE_LOCK_R;
        default:    return &GPIO_PORTF_LOCK_R;
    }
}

static volatile uint32_t *GetCrReg(uint8_t port)
{
    switch (port)
    {
        case PORTA: return &GPIO_PORTA_CR_R;
        case PORTB: return &GPIO_PORTB_CR_R;
        case PORTC: return &GPIO_PORTC_CR_R;
        case PORTD: return &GPIO_PORTD_CR_R;
        case PORTE: return &GPIO_PORTE_CR_R;
        default:    return &GPIO_PORTF_CR_R;
    }
}

void DIO_Init(uint8_t port, uint8_t pin, uint8_t direction)
{
    volatile uint32_t delay;
    uint32_t mask = (1UL << pin);

    // enable port clock and wait for it to settle
    SYSCTL_RCGCGPIO_R |= (1UL << port);
    delay = SYSCTL_RCGCGPIO_R;
    delay = SYSCTL_RCGCGPIO_R;
    (void)delay;

    // unlock pin so locked pins like pf0/pd7 work too
    *GetLockReg(port) = GPIO_LOCK_KEY;
    *GetCrReg(port) |= mask;

    // set plain digital gpio mode
    *GetAfselReg(port) &= ~mask;
    *GetAmselReg(port) &= ~mask;

    if (direction == OUTPUT)
    {
        *GetDirReg(port) |= mask;
    }
    else
    {
        *GetDirReg(port) &= ~mask;
    }

    *GetDenReg(port) |= mask;
    *GetLockReg(port) = 0;
}

void DIO_WritePin(uint8_t port, uint8_t pin, uint8_t value)
{
    uint32_t mask = (1UL << pin);

    if (value != LOW)
    {
        *GetDataReg(port) |= mask;
    }
    else
    {
        *GetDataReg(port) &= ~mask;
    }
}

uint8_t DIO_ReadPin(uint8_t port, uint8_t pin)
{
    return ((*GetDataReg(port) & (1UL << pin)) != 0) ? HIGH : LOW;
}

void DIO_TogglePin(uint8_t port, uint8_t pin)
{
    *GetDataReg(port) ^= (1UL << pin);
}

void DIO_SetPUR(uint8_t port, uint8_t pin, uint8_t enable)
{
    uint32_t mask = (1UL << pin);

    if (enable == ENABLE)
    {
        *GetPurReg(port) |= mask;
    }
    else
    {
        *GetPurReg(port) &= ~mask;
    }
}

void DIO_SetPDR(uint8_t port, uint8_t pin, uint8_t enable)
{
    uint32_t mask = (1UL << pin);

    if (enable == ENABLE)
    {
        *GetPdrReg(port) |= mask;
    }
    else
    {
        *GetPdrReg(port) &= ~mask;
    }
}
