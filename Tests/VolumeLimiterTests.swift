import Combine
import Foundation

private final class TestOutput {
  let id: String
  var level: Float
  var writes: [Float] = []
  var changed: (() -> Void)?
  var muted = false
  var hasHardwareMute = true
  var hardwareStep: Float?
  var acceptsWrites = true

  init(_ id: String, level: Float) {
    self.id = id
    self.level = level
  }

  var control: VolumeOutput {
    VolumeOutput(id: self.id, name: "USB Audio", read: { self.level }, write: { value in
      guard self.acceptsWrites else { return false }
      self.writes.append(value)
      if let step = self.hardwareStep {
        self.level = (value / step).rounded() * step
      } else {
        self.level = value
      }
      return true
    }, readMute: { self.hasHardwareMute ? self.muted : nil }, setMute: { muted in
      self.muted = muted
      return true
    }, observe: { changed in
      self.changed = changed
      return AnyCancellable { self.changed = nil }
    })
  }
}

@main
private enum VolumeLimiterTests {
  static func main() {
    let suite = "VolumeLimiterTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let dac = TestOutput("usb:device1", level: 0.98)
    let headphones = TestOutput("usb:device2", level: 0.7)
    let outputs = [dac.control, headphones.control]
    var selected: String? = dac.id
    let limiter = VolumeLimiter(defaults: defaults, defaultOutputID: { selected })
    limiter.refreshOutputs(outputs)
    precondition(!limiter.enabled && !limiter.limitsCurrentOutput)
    limiter.setLimit(for: dac.id, percent: 91)
    limiter.setLimit(for: headphones.id, percent: 65)
    precondition(dac.writes.isEmpty && headphones.writes.isEmpty)

    limiter.setEnabled(true)
    precondition(dac.level == 0.91 && headphones.writes.isEmpty)
    dac.level = 0.87
    dac.changed?()
    precondition(dac.level == 0.87)
    dac.muted = true
    for _ in 0 ..< 50 {
      precondition(limiter.stepVolume(up: true, fine: false) == 0.91)
    }
    precondition(dac.writes == [0.91, 0.91] && !dac.muted)
    dac.level = 1
    dac.changed?()
    precondition(dac.level == 0.91)
    dac.changed?()
    dac.level = 0.79167956
    for percent in 80 ... 91 {
      let expected = Float(percent) / 100
      precondition(limiter.stepVolume(up: true, fine: true) == expected && dac.level == expected)
    }
    precondition(limiter.stepVolume(up: true, fine: true) == 0.91 && dac.level == 0.91)
    precondition(limiter.stepVolume(up: false, fine: true) == 0.90 && dac.level == 0.90)
    dac.level = 0.84871966
    precondition(limiter.stepVolume(up: true, fine: true) == 0.86 && dac.level == 0.86)
    dac.level = 0.25
    precondition(limiter.stepVolume(up: true, fine: true) == 0.26)
    precondition(limiter.stepVolume(up: false, fine: true) == 0.25)
    precondition(limiter.toggleMute() == 0 && dac.muted)
    precondition(limiter.toggleMute() == 0.25 && !dac.muted)
    precondition(limiter.stepVolume(up: true, fine: true) == 0.26)
    dac.hasHardwareMute = false
    precondition(limiter.toggleMute() == 0 && dac.level == 0)
    let reopened = VolumeLimiter(defaults: defaults, defaultOutputID: { selected })
    reopened.refreshOutputs(outputs)
    precondition(reopened.toggleMute() == 0.26 && dac.level == 0.26)
    limiter.refreshOutputs(outputs)
    precondition(limiter.toggleMute() == 0)
    precondition(limiter.stepVolume(up: true, fine: false) == 0.0625)
    precondition(limiter.stepVolume(up: false, fine: false) == 0)
    precondition(limiter.toggleMute() == 0 && dac.level == 0)
    dac.level = 0.26
    dac.hasHardwareMute = true
    dac.acceptsWrites = false
    precondition(limiter.stepVolume(up: true, fine: false) == nil && dac.level == 0.26)
    dac.acceptsWrites = true

    let queuedChange = dac.changed
    selected = headphones.id
    dac.level = 1
    queuedChange?()
    precondition(dac.level == 1 && limiter.stepVolume(up: true, fine: false) == nil)
    limiter.refreshOutputs(outputs)
    precondition(dac.changed == nil && headphones.level == 0.65)
    headphones.level = 1
    headphones.changed?()
    precondition(headphones.level == 0.65 && dac.level == 1)

    selected = nil
    limiter.refreshOutputs([])
    precondition(headphones.changed == nil && limiter.limits.count == 2)
    let reconnected = TestOutput(dac.id, level: 1)
    selected = dac.id
    limiter.refreshOutputs([reconnected.control])
    precondition(reconnected.level == 0.91 && dac.level == 1)
    limiter.setLimit(for: dac.id, percent: 0)
    precondition(reconnected.level == 0 && limiter.stepVolume(up: true, fine: false) == 0)
    limiter.setLimit(for: dac.id, percent: 100)
    precondition(!limiter.limitsCurrentOutput && reconnected.changed == nil && reconnected.level == 0)

    reconnected.level = 1
    reconnected.hardwareStep = 0.125
    limiter.setLimit(for: dac.id, percent: 84)
    RunLoop.main.run(until: Date().addingTimeInterval(0.25))
    precondition(reconnected.level == 0.75)
    let count = reconnected.writes.count
    for _ in 0 ..< 10 {
      _ = limiter.stepVolume(up: true, fine: false)
      reconnected.changed?()
      precondition(reconnected.level <= 0.84)
    }
    precondition(reconnected.writes[count...].allSatisfy { $0 <= 0.84 })
    let restored = VolumeLimiter(defaults: defaults, defaultOutputID: { selected })
    precondition(restored.enabled && restored.limits == limiter.limits)

    limiter.setEnabled(false)
    reconnected.level = 1
    precondition(reconnected.changed == nil && limiter.stepVolume(up: true, fine: false) == nil)
    defaults.set(true, forKey: PrefKey.useFineScaleVolume.rawValue)
    precondition(limiter.canUseFineScale && !limiter.limitsCurrentOutput && reconnected.changed == nil)
    reconnected.level = 0.50
    for percent in 51 ... 59 {
      precondition(limiter.stepVolume(up: true, fine: true) == Float(percent) / 100)
    }
    precondition(reconnected.level == 0.625)
    for percent in (50 ... 58).reversed() {
      precondition(limiter.stepVolume(up: false, fine: true) == Float(percent) / 100)
    }
    precondition(reconnected.level == 0.50)
    reconnected.level = 0.75
    precondition(limiter.stepVolume(up: false, fine: true) == 0.74)
    defaults.set(false, forKey: PrefKey.useFineScaleVolume.rawValue)
    precondition(!limiter.canUseFineScale && limiter.stepVolume(up: false, fine: true) == nil)
    reconnected.level = 1
    limiter.removeLimit(for: dac.id)
    limiter.setEnabled(true)
    precondition(reconnected.level == 1 && !limiter.limitsCurrentOutput)
    defaults.removePersistentDomain(forName: suite)
    limiter.reloadSettings()
    precondition(limiter.limits.isEmpty && !limiter.enabled)
    print("Passed volume limit checks for keyboard repeats, external changes, device routing, hardware steps and persistence.")
  }
}
