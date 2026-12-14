// home appliances control main program
#include <stdint.h>
#include "systick.h"
#include "relay.h"
#include "door.h"
#include "lm35.h"
#include "bluetooth.h"
#include "app.h"

int main(void)
{
    char line[BT_LINE_MAX];

    // initialize all hardware drivers
    SysTick_Init();
    Relay_Init();
    Door_Init();
    LM35_Init();
    BT_Init();
    __asm("  CPSIE I");

    // initialize app state and send initial door status
    App_Init(Door_GetState(), LM35_ReadTenths());
    App_OnDoorChange(Door_GetState());

    while (1)
    {
        // handle any pending bluetooth commands
        while (BT_ReadLine(line))
        {
            App_HandleLine(line);
        }

        // check debounced door change
        if (Door_Update(Millis()))
        {
            App_OnDoorChange(Door_GetState());
        }

        // read and send room temperature every second
        if (SysTick_SecondElapsed())
        {
            App_OnTemperature(LM35_ReadTenths());
        }

        // sleep until next interrupt
        __asm("  WFI");
    }
}
