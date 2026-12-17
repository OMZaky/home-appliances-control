# Home Appliances Control (TM4C123GH6PM + Flutter)

Bluetooth-controlled home appliance prototype built for **CSE322: Introduction to Embedded Systems**.  
The project is split into two folders:

- [`firmware/`](firmware) — C firmware for the **TM4C123GH6PM** LaunchPad (ready to open, build, and flash with **IAR Embedded Workbench**).
- [`mobile_app/`](mobile_app) — **Flutter** Android application using Classic Bluetooth (SPP) to communicate with the HC-05 module.

---

## 1. Project Requirements

1. **Lamp Control (R1):** Switch a 220 V lamp ON/OFF from the mobile app. The relay contacts (`COM`–`NO`) are wired **in parallel** with the existing manual wall switch so the manual switch continues to work.
2. **Power Plug Control (R2):** Switch a 220 V power socket ON/OFF from the app. The relay contacts (`COM`–`NO`) are wired **in series** with the live wire so the socket has zero power when OFF.
3. **Door Status (R3):** Read a magnetic reed door switch (`MC-38`) and display `OPEN` or `CLOSED` in the app.
4. **Room Temperature (R4):** Sample an `LM35` analog temperature sensor (`10 mV/°C`) and update the app every **1 second**.
5. **Temperature Limit & Alert (R5):** Allow the user to set a whole-number temperature threshold (°C). When room temperature rises above the limit, the board triggers an alarm and the app shows a warning banner.
6. **Timestamped Door Log (R6):** Record every door `OPEN` / `CLOSED` transition in the app using the phone's clock and persist the event list locally.

---

## 2. Hardware List & Pin Map

### Components
- TI **EK-TM4C123GXL** LaunchPad (`TM4C123GH6PM`, powered via DEBUG USB at 16 MHz default clock)
- **HC-05** Bluetooth Classic module (default 9600 baud, 8N1, pairing PIN `1234`)
- **LM35** temperature sensor (`10 mV/°C`)
- **MC-38** magnetic door reed switch (2 wires, no polarity)
- **2-Channel 5 V Relay Module** (optocoupler, active-LOW by default)
- External **5 V (>= 1 A)** DC power supply for relays, LM35, and HC-05
- 220 V lamp + manual wall switch + 220 V wall socket + mounting panel

### Fixed TM4C123 Pin Map

| Component | Module Pin | TM4C123 Pin | Notes |
| :--- | :--- | :--- | :--- |
| Lamp Relay (Channel 1) | `IN1` | `PA2` | Digital output (`LOW` = ON by default) |
| Plug Relay (Channel 2) | `IN2` | `PA3` | Digital output (`LOW` = ON by default) |
| Magnetic Door Switch | Wire 1 (Wire 2 → GND) | `PA4` | Digital input with internal pull-up (`0` = CLOSED, `1` = OPEN) |
| LM35 Temperature Sensor | `OUT` | `PE3` (`AIN0`) | 12-bit ADC0 Sequencer 3, 3.3 V reference |
| HC-05 Bluetooth | `TXD` | `PB0` (`U1Rx`) | UART1 RX, 9600 baud |
| HC-05 Bluetooth | `RXD` | `PB1` (`U1Tx`) | UART1 TX, 9600 baud |
| External 5 V Supply | `GND` | LaunchPad `GND` | **Common ground required** across LaunchPad and all 5 V modules |

> **Active-HIGH Relay Note:** Most 2-channel 5 V relay boards are active-LOW (`LOW` energizes the coil). If your module is active-HIGH, change `#define RELAY_ACTIVE_LEVEL LOW` to `HIGH` in `firmware/hal/relay.h`.

---

## 3. Wiring Summary & Smoke-Test Voltages

### Low-Voltage (5 V & 3.3 V) Side
- Feed the external **5 V** supply `+` and `-` to the breadboard `+5 V` and `GND` rails.
- Connect the breadboard `GND` rail to a LaunchPad `GND` pin (**common ground**).
- Power the relay module (`VCC`, `GND`), HC-05 (`VCC`, `GND`), and LM35 (`+Vs`, `GND`, flat face toward you: left = `+Vs`, middle = `OUT`, right = `GND`) from the 5 V rails.
- Connect signal pins according to the pin map above (`PA2`, `PA3`, `PA4`, `PE3`, `PB0`, `PB1`).
- Never feed 5 V directly into any TM4C123 GPIO pin or into the `3V3`/`VBUS` pins.

### High-Voltage (220 V AC) Side *(only with mains unplugged)*
- **Lamp (Parallel):** Connect Live (`L`) to both one terminal of the manual switch and `COM1` of Relay 1. Connect the other terminal of the manual switch and `NO1` of Relay 1 together to the lamp live terminal; connect Neutral (`N`) to the lamp neutral terminal.
- **Plug (Series):** Connect Live (`L`) to `COM2` of Relay 2, `NO2` to the socket live terminal, and Neutral (`N`) to the socket neutral terminal.

### Multimeter Smoke Test (Black probe on GND)
- `+5 V` rail: `~5.0 V`
- `LM35 OUT` (`PE3`): `~0.24 V` at 24 °C (`10 mV/°C`)
- `PA2` / `PA3` (idle, relays OFF): `3.3 V` (active-LOW)
- `PA4` door closed: `0.0 V`; door open: `3.3 V`

---

## 4. Bluetooth ASCII Protocol (9600 Baud, `\n`-Terminated)

Both directions exchange plain ASCII lines ending in `\n` (the firmware also ignores `\r` for `\r\n` clients).

| Direction | Message | Meaning |
| :--- | :--- | :--- |
| App → Board | `LAMP:1` / `LAMP:0` | Turn lamp relay ON or OFF |
| App → Board | `PLUG:1` / `PLUG:0` | Turn plug relay ON or OFF |
| App → Board | `LIMIT:30` | Set temperature alarm limit in °C (whole integer, negative allowed) |
| App → Board | `STATUS?` | Request full state (board replies with 5 lines: `LAMP`, `PLUG`, `DOOR`, `TEMP`, `ALARM`) |
| Board → App | `TEMP:27.5` | Room temperature in °C, sent every 1 second |
| Board → App | `DOOR:OPEN` / `DOOR:CLOSED` | Sent on every debounced door state change |
| Board → App | `ALARM:1` / `ALARM:0` | Sent when temperature crosses above or back to/below limit |
| Board → App | `ACK:<cmd>` | Confirms `LAMP`, `PLUG`, or `LIMIT` command |
| Board → App | `ERR:<line>` | Sent when an unrecognized command is received |

---

## 5. Firmware Architecture & Flashing (`firmware/`)

```text
firmware/
├── inc/tm4c123gh6pm.h       # register definitions for tm4c123gh6pm
├── mcal/                    # dio, adc (ss3), uart1 (9600 + rx isr), systick (1 ms)
├── hal/                     # relay, door (50 ms debounce), lm35 (16x avg), bluetooth
├── app/                     # protocol parser, app state/alarm, main loop (wfi)
├── startup/startup_ewarm.c  # cortex-m4 vector table wired to systick, gpioa, uart1
├── HomeAppliances.ewp       # iar embedded workbench project
└── HomeAppliances.eww       # iar workspace
```

### Interrupts & Main Loop
- **`UART1_Handler` (IRQ 6):** Stores each incoming HC-05 byte in a 64-byte ring buffer (`FIFOs` disabled, 16 MHz clock → `IBRD=104`, `FBRD=11`).
- **`GPIOPortA_Handler` (IRQ 0):** Captures both edges on `PA4` and records `Millis()`; `Door_Update()` confirms the new state after 50 ms of quiet.
- **`SystickHandler`:** 1 ms tick (`RELOAD = 15999`) providing `Millis()` and a 1-second flag for `LM35_ReadTenths()`.
- **`main()`:** Processes buffered commands, door updates, and 1-second temperature reads, then sleeps with `WFI`.

### How to Build & Burn to Tiva-C (IAR Embedded Workbench)
1. Open **`firmware/HomeAppliances.eww`** in **IAR Embedded Workbench for ARM** (v9.0+).
2. Plug the USB cable into the LaunchPad's **DEBUG** port (set the board power slide switch to `DEBUG`).
3. Verify `Project → Options → Debugger → Driver` is set to **TI Stellaris** (ICDI) if downloading directly to hardware.
4. Click **Project → Rebuild All** (`0 errors, 0 warnings`).
5. Click **Project → Download and Debug** (`Ctrl+D`), then **Debug → Go** (`F5`) or reset the board.

---

## 6. Mobile App (`mobile_app/`)

```text
mobile_app/lib/
├── main.dart            # light/dark material 3 app shell and 4-tab navigation
├── app_log.dart         # event log model and categories (door, lamp, plug, alarm, system)
├── bt_controller.dart   # bluetooth classic spp, optimistic relay switching, timers, rules, logs
├── home_screen.dart     # animated dashboard: connect, alert, temp, graph, controls, protection
├── temp_chart.dart      # live 1-second temperature graph with dashed alert limit line
├── logs_screen.dart     # dedicated event log page with category filter chips
├── terminal_screen.dart # raw ascii console with quick commands and \n / \r\n toggle
└── settings_screen.dart # demo mode, dark mode, °c/°f unit, haptics, pin map, clear logs
```

### Features
- **Instant Relay Switching:** Optimistic UI updates with haptic feedback, stale-ACK protection, and automatic `STATUS?` resync if an ACK is missed — no sluggish or lagging toggles.
- **Live Temperature Graph:** Real-time chart of the latest 45 one-second `TEMP:` readings with a dashed threshold line for the current alert limit.
- **Overheat Protection:** Choose **Alert Only**, **Auto-Cool** (turns the power plug ON while hot and OFF once normal), or **Safety Cut** (cuts socket power immediately on overheat).
- **Auto-Off Countdown Timers:** Set preset countdown timers (`10s`, `1m`, `5m`, `15m`, `30m`) on the Lamp or Power Plug cards.
- **Filterable Event Logs:** Dedicated **Logs** tab recording timestamped Door (`OPEN`/`CLOSED`), Lamp, Plug, Alarm, and System events persisted locally via `shared_preferences`, with filter chips for each category.
- **Settings & Demo Mode:** Dedicated **Settings** tab with **Demo Mode** (simulates the board without hardware), Dark Mode, `°C`/`°F` unit toggle, Haptics, and a color-coded TM4C123 pin map reference.

### Build & Run
```bash
cd mobile_app
flutter pub get
flutter build apk --release
```
Install the generated APK (`mobile_app/build/app/outputs/flutter-apk/app-release.apk`) on an Android phone, pair with **HC-05** (PIN `1234`) in Android Bluetooth settings, then open **Home Control** and tap **Connect**.

---

## 7. Quick Troubleshooting

| Symptom | Likely Cause | Fix |
| :--- | :--- | :--- |
| Pairs with HC-05, no data | `TX`/`RX` not crossed or missing common GND | Wire `HC-05 TXD → PB0`, `HC-05 RXD → PB1`, and join supply `GND` to LaunchPad `GND` |
| Garbage characters | Baud mismatch or floating ground | Verify 16 MHz clock (`IBRD=104`, `FBRD=11`) and common `GND` |
| Relays work backwards | Active-HIGH vs active-LOW module | Flip `RELAY_ACTIVE_LEVEL` in `firmware/hal/relay.h` |
| Relay LED lights, no click | Powered from 3.3 V instead of 5 V | Power relay `VCC` from the external 5 V supply |
| Door status random | Pull-up missing on `PA4` | Check `DIO_SetPUR(PORTA, PIN4, ENABLE)` and reed GND wire |
| Temperature reads `0` or jumps | `AMSEL` off or LM35 legs reversed | Flat face toward you: left `+Vs` (5 V), middle `OUT` (`PE3`), right `GND` |
