import SwiftUI

struct KeyboardSettingsView: View {
  @ObservedObject var preferences: SettingsPreferences
  let limiter: VolumeLimiter

  var body: some View {
    Form {
      self.brightness
      self.volume
      Section("Output volume limit") {
        VolumeLimiterSettingsView(limiter: self.limiter)
      }
    }.formStyle(.grouped)
  }

  private var brightness: some View {
    let mode = self.preferences.integer(.keyboardBrightness)
    let target = self.preferences.integer(.multiKeyboardBrightness)
    let selected = KeyboardBrightness(rawValue: mode.wrappedValue)
    return Section {
      Picker("keyboard.brightnessMode", selection: mode) {
        Text("keyboard.brightness.standard").tag(KeyboardBrightness.media.rawValue)
        Text("keyboard.brightness.custom").tag(KeyboardBrightness.custom.rawValue)
        Text("keyboard.brightness.both").tag(KeyboardBrightness.both.rawValue)
        Text("keyboard.brightness.disabled").tag(KeyboardBrightness.disabled.rawValue)
      }
      if selected == .media { self.hint("keyboard.mediaHint") }
      if selected == .media || selected == .both {
        Toggle("keyboard.alternate", isOn: self.preferences.boolean(.disableAltBrightnessKeys))
        self.hint("keyboard.alternateHint")
      }
      if selected == .custom || selected == .both {
        self.shortcuts("keyboard.brightness", up: .brightnessUp, down: .brightnessDown)
        self.shortcuts("keyboard.contrast", up: .contrastUp, down: .contrastDown)
      }
      Picker("keyboard.brightness.target", selection: target) {
        Text("keyboard.mouse").tag(MultiKeyboardBrightness.mouse.rawValue)
        Text("keyboard.allDisplays").tag(MultiKeyboardBrightness.allScreens.rawValue)
        Text("keyboard.focus").tag(MultiKeyboardBrightness.focusInsteadOfMouse.rawValue)
      }.disabled(selected == .disabled)
      if target.wrappedValue == MultiKeyboardBrightness.focusInsteadOfMouse.rawValue {
        self.hint("keyboard.focusHint")
      }
      Toggle("keyboard.brightness.fine", isOn: self.preferences.boolean(.useFineScaleBrightness))
        .disabled(selected == .disabled).help("keyboard.fineHint")
    }
  }

  private var volume: some View {
    let mode = self.preferences.integer(.keyboardVolume)
    let target = self.preferences.integer(.multiKeyboardVolume)
    let selected = KeyboardVolume(rawValue: mode.wrappedValue)
    return Section {
      Picker("keyboard.volumeMode", selection: mode) {
        Text("keyboard.volume.standard").tag(KeyboardVolume.media.rawValue)
        Text("keyboard.volume.custom").tag(KeyboardVolume.custom.rawValue)
        Text("keyboard.volume.both").tag(KeyboardVolume.both.rawValue)
        Text("keyboard.volume.disabled").tag(KeyboardVolume.disabled.rawValue)
      }
      if selected == .custom || selected == .both {
        self.shortcuts("keyboard.volume", up: .volumeUp, down: .volumeDown)
        LabeledContent("keyboard.mute") {
          ShortcutField(name: .mute, placeholder: String(localized: "Mute"))
        }
      }
      Picker("keyboard.volume.target", selection: target) {
        Text("keyboard.volume.mouse").tag(MultiKeyboardVolume.mouse.rawValue)
        Text("keyboard.allVolume").tag(MultiKeyboardVolume.allScreens.rawValue)
        Text("keyboard.audioMatching").tag(MultiKeyboardVolume.audioDeviceNameMatching.rawValue)
      }.disabled(selected == .disabled)
      if target.wrappedValue == MultiKeyboardVolume.audioDeviceNameMatching.rawValue {
        self.hint("keyboard.audioHint")
      } else {
        self.hint("keyboard.volumeHint")
      }
      Toggle("keyboard.volume.fine", isOn: self.preferences.boolean(.useFineScaleVolume))
        .disabled(selected == .disabled).help("keyboard.fineHint")
    }
  }

  private func hint(_ text: LocalizedStringKey) -> some View {
    Text(text).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
  }

  private func shortcuts(_ title: LocalizedStringKey, up: KeyboardShortcuts.Name, down: KeyboardShortcuts.Name) -> some View {
    LabeledContent(title) {
      HStack {
        ShortcutField(name: up, placeholder: String(localized: "Increase"))
        ShortcutField(name: down, placeholder: String(localized: "Decrease"))
      }
    }
  }
}

private struct ShortcutField: NSViewRepresentable {
  let name: KeyboardShortcuts.Name
  let placeholder: String

  func makeNSView(context _: Context) -> KeyboardShortcuts.RecorderCocoa {
    KeyboardShortcuts.RecorderCocoa(for: self.name)
  }

  func updateNSView(_ view: KeyboardShortcuts.RecorderCocoa, context _: Context) {
    view.placeholderString = self.placeholder
  }
}
