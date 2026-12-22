// uart1 driver at 9600 baud with rx interrupt
#include "uart1.h"
#include "tm4c123gh6pm.h"

static volatile char rxBuffer[UART1_RX_BUFFER_SIZE];
static volatile uint8_t rxHead = 0;
static volatile uint8_t rxTail = 0;

void UART1_Init(void)
{
    volatile uint32_t delay;

    // enable uart1 and port b clocks
    SYSCTL_RCGCUART_R |= 0x02;
    delay = SYSCTL_RCGCUART_R;
    SYSCTL_RCGCGPIO_R |= 0x02;
    delay = SYSCTL_RCGCGPIO_R;
    (void)delay;

    // disable uart1 during setup
    UART1_CTL_R &= ~UART_CTL_UARTEN;

    // 9600 baud at 16 mhz clock: 16000000 / (16 * 9600) = 104.1667
    UART1_IBRD_R = 104;
    UART1_FBRD_R = 11;

    // 8n1 with fifos off so every byte triggers an interrupt
    UART1_LCRH_R = UART_LCRH_WLEN_8;

    // pb0 is u1rx (with pull-up) and pb1 is u1tx
    GPIO_PORTB_AFSEL_R |= 0x03;
    GPIO_PORTB_PCTL_R = (GPIO_PORTB_PCTL_R & 0xFFFFFF00UL) | 0x00000011UL;
    GPIO_PORTB_DEN_R |= 0x03;
    GPIO_PORTB_PUR_R |= 0x01;
    GPIO_PORTB_AMSEL_R &= ~0x03;

    // enable uart1 rx interrupt in nvic irq 6
    UART1_ICR_R = UART_ICR_RXIC;
    UART1_IM_R |= UART_IM_RXIM;
    NVIC_EN0_R |= (1UL << 6);

    UART1_CTL_R = (UART_CTL_UARTEN | UART_CTL_TXE | UART_CTL_RXE);
}

void UART1_Handler(void)
{
    uint32_t dr;
    uint8_t next;
    char c;

    while ((UART1_FR_R & UART_FR_RXFE) == 0)
    {
        dr = UART1_DR_R;
        // drop framing, parity, break, and overrun glitch bytes
        if ((dr & 0x00000F00UL) != 0)
        {
            continue;
        }
        c = (char)(dr & 0xFF);
        next = (uint8_t)((rxHead + 1) % UART1_RX_BUFFER_SIZE);
        if (next != rxTail)
        {
            rxBuffer[rxHead] = c;
            rxHead = next;
        }
    }
    UART1_ICR_R = UART_ICR_RXIC;
}

void UART1_SendChar(char data)
{
    while ((UART1_FR_R & UART_FR_TXFF) != 0) {}
    UART1_DR_R = (uint32_t)data;
}

void UART1_SendString(const char *str)
{
    while (*str != '\0')
    {
        UART1_SendChar(*str);
        str++;
    }
}

uint8_t UART1_IsDataAvailable(void)
{
    uint8_t head = rxHead;
    uint8_t tail = rxTail;
    return (head != tail) ? 1 : 0;
}

char UART1_ReadChar(void)
{
    uint8_t tail = rxTail;
    char c = rxBuffer[tail];
    rxTail = (uint8_t)((tail + 1) % UART1_RX_BUFFER_SIZE);
    return c;
}
