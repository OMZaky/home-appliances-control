// 2-channel relay module driver
#include "relay.h"

static uint8_t relayState[2] = {RELAY_OFF, RELAY_OFF};

static uint8_t GetPin(uint8_t relay)
{
    return (relay == RELAY_LAMP) ? RELAY_LAMP_PIN : RELAY_PLUG_PIN;
}

void Relay_Init(void)
{
    DIO_Init(RELAY_PORT, RELAY_LAMP_PIN, OUTPUT);
    DIO_Init(RELAY_PORT, RELAY_PLUG_PIN, OUTPUT);

    Relay_Set(RELAY_LAMP, RELAY_OFF);
    Relay_Set(RELAY_PLUG, RELAY_OFF);
}

void Relay_Set(uint8_t relay, uint8_t state)
{
    uint8_t level;

    if (state == RELAY_ON)
    {
        level = RELAY_ACTIVE_LEVEL;
    }
    else
    {
        level = !RELAY_ACTIVE_LEVEL;
    }

    DIO_WritePin(RELAY_PORT, GetPin(relay), level);
    relayState[relay] = state;
}

uint8_t Relay_Get(uint8_t relay)
{
    return relayState[relay];
}
