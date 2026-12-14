// application logic header
#ifndef APP_H_
#define APP_H_

#include <stdint.h>

#define APP_DEFAULT_LIMIT   30

void App_Init(uint8_t doorState, int16_t initTempTenths);
void App_HandleLine(const char *line);
void App_OnDoorChange(uint8_t doorState);
void App_OnTemperature(int16_t tempTenths);
void App_FormatTenths(int16_t tenths, char *out);
uint8_t App_GetAlarm(void);
int16_t App_GetLimit(void);

#endif
