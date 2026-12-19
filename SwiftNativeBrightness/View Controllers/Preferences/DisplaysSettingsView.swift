//  Copyright © MonitorControl. @JoniVR, @theOneyouseek, @waydabber and others

import SwiftUI

struct DisplaysSettingsView: View {
  static func isImac() -> Bool {
    let platformExpertDevice = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
    guard platformExpertDevice != 0 else { return false }
    defer { IOObjectRelease(platformExpertDevice) }
    if let modelIdentifier = IORegistryEntryCreateCFProperty(platformExpertDevice, "model" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? String {
      return modelIdentifier.contains("iMac")
    }
    return false
  }

  struct DisplayInfo {
    var displayType = ""
    var displayImage = ""
    var controlMethod = ""
    var controlStatus = ""
  }

  static func getDisplayInfo(display: Display) -> DisplayInfo {
    var displayType = String(localized: "Other Display", comment: "Shown in the Display Settings")
    var displayImage = "display.trianglebadge.exclamationmark"
    var controlMethod = String(localized: "No Control", comment: "Shown in the Display Settings") + "  ⚠️"
    var controlStatus = String(localized: "This display has an unspecified control status.", comment: "Shown in the Display Settings")
    if display.isVirtual, !display.isDummy {
      displayType = String(localized: "Virtual Display", comment: "Shown in the Display Settings")
      displayImage = "tv.and.mediabox"
      controlMethod = String(localized: "Software (shade)", comment: "Shown in the Display Settings") + "  ⚠️"
      controlStatus = String(localized: "This is a virtual display (examples: AirPlay, Sidecar, display connected via a DisplayLink Dock or similar) which does not allow hardware or software gammatable control. Shading is used as a substitute but only in non-mirror scenarios. Mouse cursor will be unaffected and artifacts may appear when entering/leaving full screen mode.", comment: "Shown in the Display Settings")
    } else if display is OtherDisplay, !display.isDummy {
      displayType = String(localized: "External Display", comment: "Shown in the Display Settings")
      displayImage = "display"
      if let otherDisplay: OtherDisplay = display as? OtherDisplay {
        if otherDisplay.isSwOnly() {
          if otherDisplay.readPrefAsBool(key: .avoidGamma) {
            controlMethod = String(localized: "Software (shade)", comment: "Shown in the Display Settings") + "  ⚠️"
          } else {
            controlMethod = String(localized: "Software (gamma)", comment: "Shown in the Display Settings") + "  ⚠️"
          }
          displayImage = "display.trianglebadge.exclamationmark"
          controlStatus = String(localized: "This display allows for software brightness control via gamma table manipulation or shade as it does not support hardware control. Reasons for this might be using the HDMI port of a Mac mini (which blocks hardware DDC control) or having a blacklisted display.", comment: "Shown in the Display Settings")
        } else {
          if otherDisplay.isSw() {
            if otherDisplay.readPrefAsBool(key: .avoidGamma) {
              controlMethod = String(localized: "Software (shade, forced)", comment: "Shown in the Display Settings")
            } else {
              controlMethod = String(localized: "Software (gamma, forced)", comment: "Shown in the Display Settings")
            }
            controlStatus = String(localized: "This display is reported to support hardware DDC control but the current settings allow for software control only.", comment: "Shown in the Display Settings")
          } else {
            controlMethod = String(localized: "Hardware (DDC)", comment: "Shown in the Display Settings")
            controlStatus = String(localized: "This display is reported to support hardware DDC control. If you encounter issues, you can disable hardware DDC control to force software control.", comment: "Shown in the Display Settings")
          }
        }
      }
    } else if !display.isDummy, let appleDisplay: AppleDisplay = display as? AppleDisplay {
      if appleDisplay.isBuiltIn() {
        displayType = String(localized: "Built-in Display", comment: "Shown in the Display Settings")
        if self.isImac() {
          displayImage = "desktopcomputer"
        } else {
          displayImage = "laptopcomputer"
        }
      } else {
        displayType = String(localized: "External Display", comment: "Shown in the Display Settings")
        displayImage = "display"
      }
      controlMethod = String(localized: "Hardware (Apple)", comment: "Shown in the Display Settings")
      controlStatus = String(localized: "This display supports native Apple brightness protocol. This allows macOS to control this display without SwiftNativeBrightness as well.", comment: "Shown in the Display Settings")
    }
    return DisplayInfo(displayType: displayType, displayImage: displayImage, controlMethod: controlMethod, controlStatus: controlStatus)
  }

  @ObservedObject var preferences: SettingsPreferences
  @State private var displays: [DisplaySettings] = []

  private func reload() {
    self.displays = DisplayManager.shared.getAllDisplays().map(DisplaySettings.init)
  }

  var body: some View {
    let advanced = self.preferences.boolean(.showAdvancedSettings)
    VStack(spacing: 0) {
      Form {
        ForEach(self.displays) { model in
          DisplaySection(model: model, advanced: advanced.wrappedValue)
        }
      }.formStyle(.grouped)
      Divider()
      Toggle("displays.advanced", isOn: advanced).padding()
    }
    .onAppear(perform: self.reload)
    .onReceive(NotificationCenter.default.publisher(for: .displaySettingsChanged).receive(on: RunLoop.main)) { _ in self.reload() }
  }
}

private struct DisplaySection: View {
  @ObservedObject var model: DisplaySettings
  let advanced: Bool
  @State private var confirmDelay = false

  var body: some View {
    let info = DisplaysSettingsView.getDisplayInfo(display: self.model.display)
    Section {
      HStack {
        Image(systemName: info.displayImage).font(.title)
        EditField(value: self.model.name, commit: self.model.rename)
        Button("displays.resetName") { self.model.rename(self.model.display.name) }
      }
      LabeledContent("displays.id", value: String(self.model.id))
      LabeledContent("displays.type", value: info.displayType)
      LabeledContent("displays.method", value: info.controlMethod).help(info.controlStatus)
      Toggle("displays.keyboard", isOn: self.model.toggle(.isDisabled, inverted: true))
      Toggle("displays.hardware", isOn: Binding(get: { self.model.hardware }, set: self.model.setHardware))
        .disabled(!self.model.supportsDDC)
      Toggle("displays.hideOSD", isOn: self.model.toggle(.hideOsd)).disabled(!self.model.hardware)
      Toggle("displays.gamma", isOn: self.model.toggle(.avoidGamma))
        .disabled(self.model.other?.isSw() != true || self.model.display.isVirtual)
      if self.advanced {
        Text("displays.warning").foregroundStyle(.orange)
        self.command(.brightness, title: "displays.brightness")
        if self.model.supportsDDC {
          self.command(.audioSpeakerVolume, title: "displays.volume")
          self.command(.contrast, title: "displays.contrast")
          self.ddcOptions
        }
      }
      Button("displays.reset", action: self.model.reset)
    } header: {
      Text(self.model.name)
    }
  }

  private var ddcOptions: some View {
    Group {
      Picker("displays.polling", selection: self.model.polling) {
        Text("displays.polling.none").tag(PollingMode.none.rawValue)
        Text("displays.polling.minimal").tag(PollingMode.minimal.rawValue)
        Text("displays.polling.normal").tag(PollingMode.normal.rawValue)
        Text("displays.polling.heavy").tag(PollingMode.heavy.rawValue)
        Text("displays.polling.custom").tag(PollingMode.custom.rawValue)
      }
      LabeledContent("displays.count") {
        EditField(value: String(self.model.other?.pollingCount ?? 0), commit: self.model.changeCount)
          .frame(width: 90).disabled(self.model.polling.wrappedValue != PollingMode.custom.rawValue)
      }
      Toggle("displays.mute", isOn: self.model.toggle(.enableMuteUnmute))
      Toggle("displays.delay", isOn: Binding(get: { self.model.toggle(.longerDelay).wrappedValue }, set: {
        if $0 { self.confirmDelay = true } else { self.model.toggle(.longerDelay).wrappedValue = false }
      }))
      .alert("Enable Longer Delay?", isPresented: self.$confirmDelay) {
        Button("No", role: .cancel) {}
        Button("Yes", role: .destructive) {
          app.setStartAtLogin(enabled: false)
          self.model.toggle(.longerDelay).wrappedValue = true
        }
      } message: {
        Text("Are you sure you want to enable a longer delay? Doing so may freeze your system and require a restart. Start at login will be disabled as a safety measure.")
      }
      LabeledContent("displays.audioOverride") {
        EditField(value: self.model.display.readPrefAsString(key: .audioDeviceNameOverride), commit: self.model.setAudioName)
        Button("displays.current") {
          if let output = app.coreAudio.defaultOutputDevice { self.model.setAudioName(output.name) }
        }
      }
    }
  }

  private func command(_ command: Command, title: LocalizedStringKey) -> some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Text(title).bold()
        Spacer()
        Toggle("displays.available", isOn: self.model.toggle(.unavailableDDC, command: command, inverted: true))
        if self.model.supportsDDC {
          Toggle("displays.invert", isOn: self.model.toggle(.invertDDC, command: command))
        }
      }
      if self.model.supportsDDC {
        HStack {
          self.limit(.minDDCOverride, command, "displays.minimum")
          self.limit(.maxDDCOverride, command, "displays.maximum")
          Text("displays.vcp")
          EditField(value: self.model.display.readPrefAsString(key: .remapDDC, for: command)) {
            self.model.remap($0, command: command)
          }
        }
        Slider(value: self.model.curve(command), in: 1 ... 9, step: 1) { Text("displays.curve") }
      }
    }.padding(.vertical, 4)
  }

  private func limit(_ key: PrefKey, _ command: Command, _ title: LocalizedStringKey) -> some View {
    HStack {
      Text(title)
      EditField(value: self.model.display.readPrefAsString(key: key, for: command)) {
        self.model.setLimit($0, key: key, command: command)
      }.frame(width: 65)
    }
  }
}

/// Apply a completed edit once, never reconfigure displays on each keystroke.
private struct EditField: View {
  let value: String
  let commit: (String) -> Void
  @State private var draft: String?
  @FocusState private var focused: Bool

  var body: some View {
    TextField("", text: Binding(get: { self.draft ?? self.value }, set: { self.draft = $0 }))
      .textFieldStyle(.roundedBorder)
      .focused(self.$focused)
      .onSubmit(self.save)
      .onChange(of: self.focused) { _, focused in if !focused { self.save() } }
      .onDisappear(perform: self.save)
  }

  private func save() {
    guard let draft else { return }
    self.draft = nil
    if draft != self.value { self.commit(draft) }
  }
}
