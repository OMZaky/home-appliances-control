// startup vector table for iar embedded workbench
#include <stdint.h>
#include "tm4c123gh6pm.h"

#pragma language=extended

void ResetISR(void);
static void NmiSR(void);
static void FaultISR(void);
static void IntDefaultHandler(void);
extern void SystickHandler(void);
extern void GPIOPortA_Handler(void);
extern void UART1_Handler(void);

extern void __iar_program_start(void);

// system stack
static uint32_t pui32Stack[256] @ ".noinit";

typedef union
{
    void (*pfnHandler)(void);
    uint32_t ui32Ptr;
} uVectorEntry;

// interrupt vector table placed at flash start
__root const uVectorEntry __vector_table[] @ ".intvec" =
{
    { .ui32Ptr = (uint32_t)pui32Stack + sizeof(pui32Stack) },
    ResetISR,                               // reset
    NmiSR,                                  // nmi
    FaultISR,                               // hard fault
    IntDefaultHandler,                      // mpu fault
    IntDefaultHandler,                      // bus fault
    IntDefaultHandler,                      // usage fault
    0,                                      // reserved
    0,                                      // reserved
    0,                                      // reserved
    0,                                      // reserved
    IntDefaultHandler,                      // svcall
    IntDefaultHandler,                      // debug monitor
    0,                                      // reserved
    IntDefaultHandler,                      // pendsv
    SystickHandler,                         // systick
    GPIOPortA_Handler,                      // gpio port a
    IntDefaultHandler,                      // gpio port b
    IntDefaultHandler,                      // gpio port c
    IntDefaultHandler,                      // gpio port d
    IntDefaultHandler,                      // gpio port e
    IntDefaultHandler,                      // uart0
    UART1_Handler,                          // uart1
    IntDefaultHandler,                      // ssi0
    IntDefaultHandler,                      // i2c0
    IntDefaultHandler,                      // pwm fault
    IntDefaultHandler,                      // pwm gen 0
    IntDefaultHandler,                      // pwm gen 1
    IntDefaultHandler,                      // pwm gen 2
    IntDefaultHandler,                      // qei0
    IntDefaultHandler,                      // adc0 seq 0
    IntDefaultHandler,                      // adc0 seq 1
    IntDefaultHandler,                      // adc0 seq 2
    IntDefaultHandler,                      // adc0 seq 3
    IntDefaultHandler,                      // watchdog
    IntDefaultHandler,                      // timer 0a
    IntDefaultHandler,                      // timer 0b
    IntDefaultHandler,                      // timer 1a
    IntDefaultHandler,                      // timer 1b
    IntDefaultHandler,                      // timer 2a
    IntDefaultHandler,                      // timer 2b
    IntDefaultHandler,                      // comp 0
    IntDefaultHandler,                      // comp 1
    IntDefaultHandler,                      // comp 2
    IntDefaultHandler,                      // sysctl
    IntDefaultHandler,                      // flash
    IntDefaultHandler,                      // gpio port f
    IntDefaultHandler,                      // gpio port g
    IntDefaultHandler,                      // gpio port h
    IntDefaultHandler,                      // uart2
    IntDefaultHandler,                      // ssi1
    IntDefaultHandler,                      // timer 3a
    IntDefaultHandler,                      // timer 3b
    IntDefaultHandler,                      // i2c1
    IntDefaultHandler,                      // qei1
    IntDefaultHandler,                      // can0
    IntDefaultHandler,                      // can1
    0,                                      // reserved
    0,                                      // reserved
    IntDefaultHandler,                      // hibernate
    IntDefaultHandler,                      // usb0
    IntDefaultHandler,                      // pwm gen 3
    IntDefaultHandler,                      // udma sw
    IntDefaultHandler,                      // udma err
    IntDefaultHandler,                      // adc1 seq 0
    IntDefaultHandler,                      // adc1 seq 1
    IntDefaultHandler,                      // adc1 seq 2
    IntDefaultHandler,                      // adc1 seq 3
    0,                                      // reserved
    0,                                      // reserved
    IntDefaultHandler,                      // gpio port j
    IntDefaultHandler,                      // gpio port k
    IntDefaultHandler,                      // gpio port l
    IntDefaultHandler,                      // ssi2
    IntDefaultHandler,                      // ssi3
    IntDefaultHandler,                      // uart3
    IntDefaultHandler,                      // uart4
    IntDefaultHandler,                      // uart5
    IntDefaultHandler,                      // uart6
    IntDefaultHandler,                      // uart7
    0, 0, 0, 0,                             // reserved
    IntDefaultHandler,                      // i2c2
    IntDefaultHandler,                      // i2c3
    IntDefaultHandler,                      // timer 4a
    IntDefaultHandler,                      // timer 4b
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0,           // reserved
    0, 0, 0, 0, 0, 0, 0, 0, 0, 0,           // reserved
    IntDefaultHandler,                      // timer 5a
    IntDefaultHandler,                      // timer 5b
    IntDefaultHandler,                      // wide timer 0a
    IntDefaultHandler,                      // wide timer 0b
    IntDefaultHandler,                      // wide timer 1a
    IntDefaultHandler,                      // wide timer 1b
    IntDefaultHandler,                      // wide timer 2a
    IntDefaultHandler,                      // wide timer 2b
    IntDefaultHandler,                      // wide timer 3a
    IntDefaultHandler,                      // wide timer 3b
    IntDefaultHandler,                      // wide timer 4a
    IntDefaultHandler,                      // wide timer 4b
    IntDefaultHandler,                      // wide timer 5a
    IntDefaultHandler,                      // wide timer 5b
    IntDefaultHandler,                      // fpu
    0, 0,                                   // reserved
    IntDefaultHandler,                      // i2c4
    IntDefaultHandler,                      // i2c5
    IntDefaultHandler,                      // gpio port m
    IntDefaultHandler,                      // gpio port n
    IntDefaultHandler,                      // qei2
    0, 0,                                   // reserved
    IntDefaultHandler,                      // gpio port p0
    IntDefaultHandler,                      // gpio port p1
    IntDefaultHandler,                      // gpio port p2
    IntDefaultHandler,                      // gpio port p3
    IntDefaultHandler,                      // gpio port p4
    IntDefaultHandler,                      // gpio port p5
    IntDefaultHandler,                      // gpio port p6
    IntDefaultHandler,                      // gpio port p7
    IntDefaultHandler,                      // gpio port q0
    IntDefaultHandler,                      // gpio port q1
    IntDefaultHandler,                      // gpio port q2
    IntDefaultHandler,                      // gpio port q3
    IntDefaultHandler,                      // gpio port q4
    IntDefaultHandler,                      // gpio port q5
    IntDefaultHandler,                      // gpio port q6
    IntDefaultHandler,                      // gpio port q7
    IntDefaultHandler,                      // gpio port r
    IntDefaultHandler,                      // gpio port s
    IntDefaultHandler,                      // pwm 1 gen 0
    IntDefaultHandler,                      // pwm 1 gen 1
    IntDefaultHandler,                      // pwm 1 gen 2
    IntDefaultHandler,                      // pwm 1 gen 3
    IntDefaultHandler                       // pwm 1 fault
};

void ResetISR(void)
{
    // enable fpu before entering c startup
    NVIC_CPAC_R |= 0x00F00000UL;
    __iar_program_start();
}

static void NmiSR(void)
{
    while (1) {}
}

static void FaultISR(void)
{
    while (1) {}
}

static void IntDefaultHandler(void)
{
    while (1) {}
}
