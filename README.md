<p align="center">
  <img src="SwiftNativeBrightness.svg" width="112" height="112" alt="SwiftNativeBrightness icon">
</p>
<h1 align="center">SwiftNativeBrightness</h1>

Control display brightness from your Mac keyboard or menu bar, and set a maximum volume for each audio output. Each display has its own brightness slider. The menu can also adjust a compatible monitor's volume and contrast, switch between light and dark appearance, and change Night Shift warmth.

**[Download for macOS 14 or later](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases/latest)** · [Release notes](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases) · [Report an issue](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/issues/new/choose)

<p align="center">
  <img src=".github/screenshot.png" width="300" alt="Menu bar controls for display brightness and Night Shift warmth">
</p>

## Install and use

1. Download the ZIP from the latest release, unzip it, and move **SwiftNativeBrightness.app** to Applications. Published builds are signed with Developer ID and notarized by Apple.
2. Open the app and click the brightness icon in the menu bar. Drag a display's slider or use the brightness keys on your keyboard.
3. To use Apple's brightness and media keys, allow SwiftNativeBrightness in **System Settings → Privacy & Security → Accessibility**. If another display utility handles the same keys, quit it first.

In **Settings**, you can assign shortcuts, sync brightness across displays, show percentages and resolutions, or enable launch at login. **Check for updates** opens this project's Releases page. To install an update, quit the app and replace it in Applications.

<details>
  <summary>General settings (shown under the app's previous name)</summary>
  <img src=".github/settings-general.png" width="840" alt="Settings window with a sidebar and general preferences">
</details>

## Choose a brightness and volume indicator

Open **Settings → Appearance → Indicator style**. The preview updates as you switch styles. When SwiftNativeBrightness handles a brightness, volume or mute key, it shows one indicator in the selected style.

**Compact (top right)** shows the level as a percentage in a small panel.

<img src=".github/indicators/compact-settings.png" width="610" alt="Appearance settings with Compact (top right) selected and its 75% volume preview">

**Classic (centered)** shows the familiar speaker or brightness symbol above a segmented bar.

<img src=".github/indicators/classic-settings.png" width="610" alt="Appearance settings with Classic (centered) selected and its segmented volume preview">

The compact panel uses the same position for volume, brightness and mute.

<p>
  <img src=".github/indicators/volume.png" width="200" alt="Volume at 91%">
  <img src=".github/indicators/brightness.png" width="200" alt="Brightness at 63%">
  <img src=".github/indicators/mute.png" width="200" alt="Muted at 0%">
</p>

## Set a volume limit for each output

In **Settings → Keyboard**, turn on **Limit volume by output**, choose **Add Output…** and set a maximum for each device with adjustable macOS volume. The settings below give the D10s USB DAC a 91% limit and headphones a 65% limit. Switching outputs or reconnecting a device restores its own limit.

<img src=".github/indicators/output-limits.png" width="615" alt="Output volume limits with the current D10s capped at 91%, headphones at 65%, and the Add Output button">

With Accessibility access, holding **Volume Up** stops at the active output’s limit. If you move the Control Center slider above that limit while SwiftNativeBrightness is running, the app brings it back down. Click the minus button beside a device to remove its limit.

## Adjust volume and brightness in 1% steps

In **Settings → Keyboard**, turn on **Use fine OSD scale for volume**. Each press of a volume key changes the requested level by one percentage point, including on outputs with a limit. For example, starting at 89% with a 91% cap, three presses of **Volume Up** show **90% → 91% → 91%**. A DAC with discrete hardware levels applies the closest level it supports within the limit.

**Use fine OSD scale for brightness and contrast** enables the same keyboard precision for display adjustments. Hold **Option + Shift** with a media key to temporarily switch between fine and regular steps.

## Supported displays

| Display | What you can control |
| --- | --- |
| Built-in and compatible Apple displays | Native backlight brightness. |
| External monitors with DDC/CI | Hardware brightness and, when the monitor provides them, volume and contrast. |
| AirPlay, Sidecar, DisplayLink and displays without hardware control | Software dimming. On supported hardware you can also combine backlight control and software dimming to go below the panel's minimum. |

Hardware control depends on the monitor and the connection. The built-in HDMI port on the 2018 Intel Mac mini, M1 Macs and the base M2 Mac mini does not support this app's DDC control. Try a direct USB-C connection if available. DisplayLink docks and monitors that require a proprietary control protocol use software dimming.

Dark Mode, Night Shift, Night Shift temperature and True Tone are available from the menu where macOS and the display support them. If a display stops responding, **Settings → Diagnostics** lets you copy the latest 200 local events. An intermittent Night Shift temperature slider freeze is still under investigation.

## Build from source

Clone this repository and open the Xcode project on a Mac.

```sh
git clone https://github.com/Anywhere-Music-Player/SwiftNativeBrightness.git
cd SwiftNativeBrightness
open SwiftNativeBrightness.xcodeproj
```

Select the **SwiftNativeBrightness** scheme and your signing team. Xcode resolves the Swift packages. The app target uses AppKit and SwiftUI and requires macOS 14 or later. The build scripts use [SwiftLint](https://github.com/realm/SwiftLint), [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) and [BartyCrouch](https://github.com/Flinesoft/BartyCrouch).

See the [test instructions](Tests/README.md) for the display communication, Night Shift and settings checks, and the [release instructions](Scripts/README.md) for signing and packaging. Pull requests target `main`.

## Credits

SwiftNativeBrightness is developed independently by [Anywhere Music Player](https://github.com/Anywhere-Music-Player). Its display control code is based on [MonitorControl](https://github.com/MonitorControl/MonitorControl). The system appearance controls were adapted from [Crisp](https://github.com/didriksg/Crisp). The project continues the idea behind our earlier [NativeDisplayBrightness](https://github.com/Anywhere-Music-Player/NativeDisplayBrightness) app.

Keyboard and audio support use [MediaKeyTap](https://github.com/MonitorControl/MediaKeyTap), [SimplyCoreAudio](https://github.com/rnine/SimplyCoreAudio) and [Swift Atomics](https://github.com/apple/swift-atomics). The bundled custom shortcut implementation was adapted from MonitorControl and BetterDisplay.

Thanks to the original MonitorControl team and contributors.

- [@waydabber](https://github.com/waydabber), maintainer, developer of [BetterDisplay](https://github.com/waydabber/BetterDisplay#readme).
- [@the0neyouseek](https://github.com/the0neyouseek) - honorary maintainer
- [@JoniVR](https://github.com/JoniVR) - honorary maintainer
- [@alin23](https://github.com/alin23) - spearheaded M1 DDC support, developer of [Lunar](https://lunar.fyi)
- [@mathew-kurian](https://github.com/mathew-kurian/) (original developer)
- [@Tyilo](https://github.com/Tyilo/) (fork)
- [@Bensge](https://github.com/Bensge/) - (used some code from his project [NativeDisplayBrightness](https://github.com/Bensge/NativeDisplayBrightness))
- [@nhurden](https://github.com/nhurden/) (for the original MediaKeyTap)
- [@kfix](https://github.com/kfix/ddcctl) (for ddcctl)
- [@reitermarkus](https://github.com/reitermarkus) (for Intel DDC support)
- [javierocasio](https://www.deviantart.com/javierocasio) (app icon background)

## License

SwiftNativeBrightness is available under the [MIT License](License.txt). UI code derived from Crisp retains its [MIT copyright notice](SwiftNativeBrightness/UI/Crisp-LICENSE.txt). Third-party dependencies retain their own licenses.
