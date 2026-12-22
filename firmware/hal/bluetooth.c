// bluetooth hc-05 line reader and sender
#include "bluetooth.h"
#include "uart1.h"
#include "systick.h"

#define BT_LINE_TIMEOUT_MS  100

static char lineBuffer[BT_LINE_MAX];
static uint8_t lineLength = 0;
static uint8_t dropping = 0;
static uint32_t lastByteMs = 0;

void BT_Init(void)
{
    UART1_Init();
    lineLength = 0;
    dropping = 0;
    lastByteMs = 0;
}

void BT_SendLine(const char *text)
{
    UART1_SendString(text);
    UART1_SendChar('\n');
}

uint8_t BT_ReadLine(char *out)
{
    char c;
    uint8_t i;

    // clear stale partial noise before a new command starts
    if ((lineLength > 0 || dropping) && ((Millis() - lastByteMs) >= BT_LINE_TIMEOUT_MS))
    {
        lineLength = 0;
        dropping = 0;
    }

    while (UART1_IsDataAvailable())
    {
        c = UART1_ReadChar();
        lastByteMs = Millis();

        if (c == '\r')
        {
            continue;
        }

        if (c == '\n')
        {
            if (dropping || lineLength == 0)
            {
                dropping = 0;
                lineLength = 0;
                continue;
            }
            for (i = 0; i < lineLength; i++)
            {
                out[i] = lineBuffer[i];
            }
            out[lineLength] = '\0';
            lineLength = 0;
            return 1;
        }

        // ignore non-printable glitch bytes
        if ((uint8_t)c < 0x20 || (uint8_t)c > 0x7E)
        {
            continue;
        }

        if (dropping)
        {
            continue;
        }

        if (lineLength < (BT_LINE_MAX - 1))
        {
            lineBuffer[lineLength] = c;
            lineLength++;
        }
        else
        {
            dropping = 1;
        }
    }

    return 0;
}
