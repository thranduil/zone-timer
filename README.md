# Zone Timer

Zone Timer is a macOS menu bar countdown timer for focus sessions and breaks. The remaining time stays visible in pixel digits while you work.

![Zone Timer running in the macOS menu bar with its Pause button and duration presets visible](docs/zone-timer-running.png)

## Download for macOS

Zone Timer requires **macOS 13 Ventura or later**. Open [GitHub Releases](https://github.com/thranduil/zone-timer/releases) and choose your DMG from the release’s **Assets**.

| Your Mac | Download |
| --- | --- |
| Apple silicon (M-series) | `Zone-Timer-Apple-Silicon.dmg` |
| Intel | `Zone-Timer-Intel.dmg` |

1. Open the DMG and drag **Zone Timer** into **Applications**.
2. Open **Zone Timer** from Applications, then click the pixel digits in the menu bar.

macOS may block the first launch of the downloaded app. [Apple’s first-launch instructions](https://support.apple.com/en-us/102445)

## Use the timer

- Pick **5, 15, 30, 45, or 60 minutes**, or use the **clock icon** to count down to the next full hour. Zone Timer remembers your last preset.
- Click **Start** to close the popover and begin the countdown in the menu bar. Open the popover again to **Pause** or **Resume**.
- When time is up, the Glass chime plays once and **DONE** appears in a pixel reveal. **DONE** stays visible until you start again or choose a different duration.
- With macOS **Reduce Motion** enabled, **DONE** appears immediately.

## Build from source

On a Mac with Swift 6 or later, run `./build-app.sh` to build the app or `./build-dmg.sh` to package it for your Mac’s architecture. Both scripts write to `build/`.

Run `swift test` with a toolchain that includes Swift Testing, such as [Xcode 16 or later](https://developer.apple.com/documentation/xcode/testing).
