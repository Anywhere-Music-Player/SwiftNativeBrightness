import SwiftUI

extension Notification.Name {
  static let displaySettingsChanged = Notification.Name("displaySettingsChanged")
}

/// Observe explicit edits only. Brightness polling also writes display defaults.
final class DisplaySettings: ObservableObject, Identifiable {
  let display: Display
  var id: CGDirectDisplayID { self.display.identifier }
  var other: OtherDisplay? { self.display as? OtherDisplay }
  var supportsDDC: Bool { self.other?.isSwOnly() == false }
  var hardware: Bool { self.other?.isSw() == false }
  var name: String {
    let value = self.display.readPrefAsString(key: .friendlyName)
    return value.isEmpty ? self.display.name : value
  }

  init(_ display: Display) { self.display = display }

  func rename(_ value: String) {
    guard !value.isEmpty, value != self.name else { return }
    self.objectWillChange.send()
    self.display.savePref(value, key: .friendlyName)
    app.updateMenusAndKeys()
  }

  func toggle(_ key: PrefKey, command: Command? = nil, inverted: Bool = false) -> Binding<Bool> {
    Binding(get: {
      if key == .hideOsd, !self.hardware { return false }
      return self.display.readPrefAsBool(key: key, for: command) != inverted
    }, set: { value in
      self.objectWillChange.send()
      if key == .enableMuteUnmute, !value, self.display.readPrefAsInt(for: .audioMuteScreenBlank) == 1 {
        self.other?.toggleMute()
      }
      if key == .avoidGamma, self.other?.isSw() == true { _ = self.display.setDirectBrightness(1) }
      self.display.savePref(value != inverted, key: key, for: command)
      if key == .unavailableDDC { _ = self.display.setDirectBrightness(1) }
      if key == .unavailableDDC || key == .invertDDC { app.configure() }
    })
  }

  func setHardware(_ enabled: Bool) {
    guard let other, self.supportsDDC else { return }
    self.objectWillChange.send()
    if enabled, other.isSw() { _ = other.setDirectBrightness(1) }
    other.savePref(!enabled, key: .forceSw)
    if enabled {
      _ = other.setDirectBrightness(1)
    } else {
      other.savePref(Float(1), for: .brightness)
    }
    app.configure()
  }

  var polling: Binding<Int> {
    Binding(get: { self.display.readPrefAsInt(key: .pollingMode) }, set: {
      self.objectWillChange.send()
      self.display.savePref($0, key: .pollingMode)
    })
  }

  func changeCount(_ text: String) {
    guard let count = Int(text), count >= 0 else { return }
    self.objectWillChange.send()
    self.other?.pollingCount = count
  }

  func setAudioName(_ value: String) {
    self.objectWillChange.send()
    self.display.savePref(value, key: .audioDeviceNameOverride)
    app.configure()
  }

  func setLimit(_ value: String, key: PrefKey, command: Command) {
    self.objectWillChange.send()
    if let number = UInt16(value) {
      self.display.savePref(Int(number), key: key, for: command)
    } else {
      self.display.removePref(key: key, for: command)
    }
    app.configure()
  }

  func curve(_ command: Command) -> Binding<Double> {
    Binding(get: {
      let value = self.display.readPrefAsInt(key: .curveDDC, for: command)
      return value == 0 ? 5 : Double(value)
    }, set: {
      self.objectWillChange.send()
      self.display.savePref(Int($0.rounded()), key: .curveDDC, for: command)
    })
  }

  static func normalizedVCP(_ text: String) -> String {
    text.split(separator: ",").compactMap { item -> String? in
      guard let value = UInt8(item.trimmingCharacters(in: .whitespaces), radix: 16), value != 0 else { return nil }
      return String(format: "%02x", value)
    }.joined(separator: ", ")
  }

  func remap(_ text: String, command: Command) {
    self.objectWillChange.send()
    self.display.savePref(Self.normalizedVCP(text), key: .remapDDC, for: command)
  }

  func reset() {
    self.objectWillChange.send()
    if self.supportsDDC {
      if self.other?.isSw() == true { _ = self.display.setDirectBrightness(1) }
      for key in [PrefKey.forceSw, .avoidGamma, .hideOsd, .longerDelay] {
        self.display.savePref(false, key: key)
      }
      self.display.savePref(PollingMode.custom.rawValue, key: .pollingMode)
      self.display.savePref("", key: .audioDeviceNameOverride)
      for command in [Command.brightness, .audioSpeakerVolume, .contrast] {
        self.display.savePref(false, key: .unavailableDDC, for: command)
        self.display.removePref(key: .minDDCOverride, for: command)
        self.display.removePref(key: .maxDDCOverride, for: command)
        self.display.savePref(5, key: .curveDDC, for: command)
        self.display.savePref(false, key: .invertDDC, for: command)
        self.display.savePref("", key: .remapDDC, for: command)
      }
    }
    self.display.savePref(false, key: .unavailableDDC, for: .brightness)
    self.display.savePref(self.display.name, key: .friendlyName)
    self.display.savePref(false, key: .isDisabled)
    _ = self.display.setDirectBrightness(1)
    app.configure()
  }
}
