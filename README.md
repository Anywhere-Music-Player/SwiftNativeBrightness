<h1 align="center">
  <img src="SwiftNativeBrightness.svg" width="88" height="88" alt=""><br>
  SwiftNativeBrightness
</h1>

<p align="center">
  <strong>Use your Mac’s brightness keys on external monitors.</strong><br>
  Dim one screen or sync them all. Adjust Night Shift and set a volume limit for each audio output.
</p>

<p align="center">
  <strong><a href="https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases/latest">Download for macOS 14+</a></strong> ·
  <a href="https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases">Release notes</a> ·
  <a href="https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/issues/new/choose">Get help</a>
</p>

<p align="center">
  <a href=".github/readme/menu.png"><img src=".github/readme/menu.png" width="880" alt="Two menu bar setups. The light menu shows separate brightness sliders, monitor contrast and volume. The dark menu shows dimmer screens and Night Shift at 63%."></a>
</p>

## 🚀 Get started

1. [Download the latest ZIP](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases/latest), unzip it and drag **SwiftNativeBrightness.app** into **Applications**. Release builds are signed with Developer ID and notarized by Apple.
2. Open the app and click the brightness icon in the menu bar. Drag a slider to adjust that screen, or scroll over it for smaller changes.
3. To use the brightness and volume keys, enable **SwiftNativeBrightness** in **System Settings → Privacy & Security → Accessibility**. Quit any other app that handles the same keys.

## 🖥️ Choose which screen changes

Keep your laptop bright for notes while you dim the monitor playing a movie. In **Settings → Keyboard**, choose whether the brightness keys follow your pointer, follow the active window or change every screen at once.

Prefer to adjust everything together? Turn on **Sync brightness changes** in **Settings → General**. Changes on a built-in or Apple display will carry over to your other screens.

<p align="center">
  <a href=".github/readme/general.png"><img src=".github/readme/general.png" width="800" alt="General settings with launch at login, smooth transitions and brightness sync enabled, plus options for startup and wake."></a>
</p>

## 🌙 Make the menu yours

In **Settings → Appearance**, give each display its own sliders, show only the screen with the menu, or use one set of controls for all displays. You can show percentages and resolutions, too.

For evening reading, switch on **Dark Mode** and **Night Shift**, then drag **Night Shift Temperature** toward **More Warm**. The menu also offers **True Tone** where supported.

<p align="center">
  <a href=".github/readme/appearance.png"><img src=".github/readme/appearance.png" width="800" alt="Appearance settings showing the compact volume indicator, brightness, volume and contrast switches, and separate controls for each display."></a>
</p>

## 🔊 Choose your indicator style

Open **Settings → Appearance → Indicator style** to preview both options. **Compact** shows the percentage in the top-right corner. **Classic** brings back the familiar macOS indicator with a segmented bar in the center of the screen.

<p align="center">
  <a href=".github/readme/indicator-styles.png"><img src=".github/readme/indicator-styles.png" width="840" alt="Volume at 75% in both previews. On the left, Compact shows a small bar and percentage at the top right. On the right, Classic shows a centered speaker with 12 of 16 segments filled."></a>
</p>

## 🎧 Give headphones their own volume limit

Switch from speakers to headphones without having to remember to turn the volume down. In **Settings → Keyboard**, enable **Limit volume by output**, choose **Add Output…** and set a maximum for each device with adjustable macOS volume.

<p align="center">
  <a href=".github/readme/limits.png"><img src=".github/readme/limits.png" width="504" alt="Desktop speakers limited to 85% and the currently selected headphones limited to 65%."></a>
</p>

In this example, holding **Volume Up** stops at **65%** on headphones and **85%** on speakers. The app remembers each limit when you reconnect. While it’s running, it also brings the volume back down if you drag the Control Center slider past the limit.

## ⌨️ Adjust in 1% steps

Hold **Option + Shift** while pressing a brightness or volume key to switch temporarily between regular and fine steps. With fine steps and a 65% limit, three presses of **Volume Up** from 63% give you **64% → 65% → 65%**.

<p align="center">
  <a href=".github/readme/indicators.png"><img src=".github/readme/indicators.png" width="720" alt="Compact on-screen indicators for brightness at 68%, volume at 65% and mute."></a>
</p>

To use fine steps by default, open **Settings → Keyboard** and enable **Use fine OSD scale for volume** or **Use fine OSD scale for brightness and contrast**. Hardware with fixed steps may round to the nearest supported level within the limit.

## 🔌 Will it work with my display?

| Your setup | Available controls |
| --- | --- |
| Built-in or compatible Apple display | Native backlight brightness |
| External monitor with DDC/CI | Hardware brightness, plus contrast and volume if the monitor supports them |
| AirPlay, Sidecar, DisplayLink or a screen without hardware control | Software dimming |

<details>
<summary><strong>🔧 My monitor doesn’t respond</strong></summary>

Hardware control depends on the monitor and connection. Check that DDC/CI is enabled in the monitor’s own menu. If you use a dock, try connecting the display directly over USB-C.

The built-in HDMI port on the 2018 Intel Mac mini, M1 Macs and the base M2 Mac mini does not support this app’s DDC control. DisplayLink docks and monitors that require a proprietary control protocol use software dimming.

If the problem persists, **Settings → Diagnostics** lets you copy the latest 200 local events. Review them before [reporting an issue](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/issues/new/choose). An intermittent issue with the Night Shift temperature slider is under investigation.

</details>

<details>
<summary><strong>🔄 How do I update?</strong></summary>

Choose **Check for updates…** in the menu bar to open [Releases](https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/releases). Download and unzip the latest build, quit the app and replace it in **Applications**.

</details>

<details>
<summary><strong>🛠️ Build from source and contribute</strong></summary>

Clone this repository on a Mac and install librsvg for the app icon.

```sh
git clone https://github.com/Anywhere-Music-Player/SwiftNativeBrightness.git
cd SwiftNativeBrightness
brew install librsvg
open SwiftNativeBrightness.xcodeproj
```

Edit [SwiftNativeBrightness.svg](SwiftNativeBrightness.svg) to change the icon in this README and the app. Xcode uses `rsvg-convert` to generate the macOS icon sizes in Derived Data during the build.

Select the **SwiftNativeBrightness** scheme and your signing team. Xcode resolves the Swift packages. The app target uses AppKit and SwiftUI and requires macOS 14 or later. The build scripts use [SwiftLint](https://github.com/realm/SwiftLint), [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) and [BartyCrouch](https://github.com/Flinesoft/BartyCrouch).

See the [test instructions](Tests/README.md) for the display communication, Night Shift and settings checks, and the [release instructions](Scripts/README.md) for signing and packaging. Pull requests target `main`.

</details>

## 🙌 Credits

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

## 📄 License

SwiftNativeBrightness is available under the [MIT License](License.txt). UI code derived from Crisp retains its [MIT copyright notice](SwiftNativeBrightness/UI/Crisp-LICENSE.txt). Third-party dependencies retain their own licenses.
