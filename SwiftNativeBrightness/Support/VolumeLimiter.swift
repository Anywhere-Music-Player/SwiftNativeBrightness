import Combine
import Foundation

/// A volume control for one connected output. The UID survives reconnects.
struct VolumeOutput: Identifiable {
  let id: String
  let name: String
  let read: () -> Float?
  let write: (Float) -> Bool
  let readMute: () -> Bool?
  let setMute: (Bool) -> Bool
  let observe: (@escaping () -> Void) -> AnyCancellable
}

struct OutputVolumeLimit: Identifiable, Codable, Equatable {
  let id: String
  let name: String
  var percent: Int
}

final class VolumeLimiter: ObservableObject {
  @Published private(set) var enabled = false
  @Published private(set) var limits: [OutputVolumeLimit] = []
  @Published private(set) var outputs: [VolumeOutput] = []
  @Published private(set) var currentID: String?

  private let defaults: UserDefaults
  private let defaultOutputID: () -> String?
  private var currentOutput: VolumeOutput?
  private var volumeObserver: AnyCancellable?
  private var observedID: String?
  private var verification: DispatchWorkItem?
  private var hardwareCap: Float?
  // One DAC step may span several percentages. Keep the keyboard's position
  // while the device still reports the level it accepted for the last request.
  private var fineStep: (requested: Float, observed: Float, awaitingReadback: Bool)?
  var keyboardRoutingChanged: (() -> Void)?

  init(defaults: UserDefaults, defaultOutputID: @escaping () -> String?) {
    self.defaults = defaults
    self.defaultOutputID = defaultOutputID
    self.reloadSettings()
  }

  func reloadSettings() {
    self.enabled = self.defaults.bool(forKey: PrefKey.volumeLimiterEnabled.rawValue)
    self.limits = self.defaults.data(forKey: PrefKey.outputVolumeLimits.rawValue)
      .flatMap { try? JSONDecoder().decode([OutputVolumeLimit].self, from: $0) } ?? []
    self.updateMonitoring()
  }

  func setEnabled(_ enabled: Bool) {
    self.enabled = enabled
    self.defaults.set(enabled, forKey: PrefKey.volumeLimiterEnabled.rawValue)
    self.updateMonitoring()
  }

  func setLimit(for id: String, percent: Int) {
    let percent = min(100, max(0, percent))
    if let index = self.limits.firstIndex(where: { $0.id == id }) {
      guard self.limits[index].percent != percent else { return }
      self.limits[index].percent = percent
    } else if let output = self.outputs.first(where: { $0.id == id }) {
      self.limits.append(OutputVolumeLimit(id: id, name: output.name, percent: percent))
    } else {
      return
    }
    self.saveLimits()
  }

  func removeLimit(for id: String) {
    self.limits.removeAll { $0.id == id }
    self.saveLimits()
  }

  private func saveLimits() {
    self.defaults.set(try? JSONEncoder().encode(self.limits), forKey: PrefKey.outputVolumeLimits.rawValue)
    self.updateMonitoring()
  }

  func refreshOutputs(_ outputs: [VolumeOutput]) {
    self.outputs = outputs
    self.currentID = self.defaultOutputID()
    self.currentOutput = outputs.first { $0.id == self.currentID }
    // A reconnected device can keep its UID and get a new Core Audio object.
    self.updateMonitoring(rebind: true)
  }

  private var cap: Float? {
    guard self.enabled, let id = self.currentOutput?.id,
          let rule = self.limits.first(where: { $0.id == id }), (0 ..< 100).contains(rule.percent)
    else { return nil }
    return Float(rule.percent) / 100
  }

  var limitsCurrentOutput: Bool { self.cap != nil }

  var canUseFineScale: Bool {
    self.currentOutput != nil && self.defaults.bool(forKey: PrefKey.useFineScaleVolume.rawValue)
  }

  private func updateMonitoring(rebind: Bool = false) {
    self.verification?.cancel()
    self.verification = nil
    self.hardwareCap = nil
    self.fineStep = nil
    let id = self.limitsCurrentOutput ? self.currentOutput?.id : nil
    let routeChanged = self.observedID != id
    if rebind || routeChanged {
      self.volumeObserver = nil
      self.observedID = id
      if id != nil {
        self.volumeObserver = self.currentOutput?.observe { [weak self] in self?.enforce() }
      }
    }
    self.enforce()
    if routeChanged, !rebind { self.keyboardRoutingChanged?() }
  }

  private func activeControl(forKeyboard: Bool = false) -> (VolumeOutput, Float)? {
    let effectiveCap = self.cap ?? (forKeyboard && self.canUseFineScale ? 1 : nil)
    guard let cap = effectiveCap, let output = self.currentOutput,
          output.id == self.defaultOutputID() else { return nil }
    return (output, cap)
  }

  private func enforce() {
    guard let (output, cap) = self.activeControl(), let current = output.read() else { return }
    guard current > cap + 0.0001 else {
      self.verification?.cancel()
      self.verification = nil
      return
    }
    guard self.verification == nil else { return }
    _ = self.writeCeiling(on: output, cap: cap)
  }

  // Some DACs round a request up to a hardware step. Allow time for the write
  // to settle, then lower the target if the device still reports an overshoot.
  private func writeCeiling(on output: VolumeOutput, cap: Float) -> Bool {
    let target = self.hardwareCap ?? cap
    guard output.write(target) else { return false }
    if let actual = output.read(), actual <= cap + 0.0001 { return true }
    let check = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.verification = nil
      guard let (active, _) = self.activeControl(), active.id == output.id,
            let actual = active.read(), actual > cap + 0.0001, target > 0 else { return }
      self.hardwareCap = max(0, target - max(actual - cap, 0.01))
      _ = self.writeCeiling(on: active, cap: cap)
    }
    self.verification = check
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: check)
    return true
  }

  func stepVolume(up: Bool, fine: Bool) -> Float? {
    guard let (output, cap) = self.activeControl(forKeyboard: true), let current = output.read() else { return nil }
    let ceiling = self.hardwareCap ?? cap
    let requested: Float
    let target: Float
    if fine {
      var base = min(cap, current)
      if let last = self.fineStep, current == last.observed ||
        (last.awaitingReadback && abs(current - last.requested) <= 0.01) {
        base = last.requested
      }
      requested = min(cap, KeyboardStep.nextPercent(from: base, up: up))
      target = min(ceiling, requested)
    } else {
      self.fineStep = nil
      let coarseStep: Float = 1 / 16
      if up {
        target = current > cap ? ceiling : max(current, min(ceiling, current + coarseStep))
      } else {
        target = min(ceiling, max(0, current - coarseStep))
      }
      requested = target
    }
    if abs(target - current) > 0.0001 {
      if target == ceiling {
        if self.verification == nil, !self.writeCeiling(on: output, cap: cap) { return nil }
      } else if !output.write(target) {
        return nil
      }
    }
    if target > 0 {
      if output.readMute() == true, !output.setMute(false) { return nil }
      let key = PrefKey.mutedOutputVolumes.rawValue
      if var levels = self.defaults.dictionary(forKey: key), levels.removeValue(forKey: output.id) != nil {
        self.defaults.set(levels, forKey: key)
      }
    }
    let observed = output.read() ?? current
    if fine {
      self.fineStep = (requested, observed, observed == current && target != current)
      return requested
    }
    return min(cap, observed)
  }

  /// Outputs without a hardware mute switch use zero gain and restore their own saved level.
  func toggleMute() -> Float? {
    self.fineStep = nil
    guard let (output, cap) = self.activeControl(forKeyboard: true), let current = output.read() else { return nil }
    let ceiling = self.hardwareCap ?? cap
    if let muted = output.readMute() {
      if muted, current > cap, !self.writeCeiling(on: output, cap: cap) { return nil }
      guard output.setMute(!muted) else { return nil }
      return muted ? min(cap, output.read() ?? current) : 0
    }

    let key = PrefKey.mutedOutputVolumes.rawValue
    var levels = self.defaults.dictionary(forKey: key) as? [String: Float] ?? [:]
    if current > 0 {
      guard output.write(0) else { return nil }
      levels[output.id] = current
    } else {
      guard let saved = levels.removeValue(forKey: output.id) else { return 0 }
      if saved >= ceiling {
        guard self.writeCeiling(on: output, cap: cap) else { return nil }
      } else if !output.write(saved) { return nil }
    }
    self.defaults.set(levels, forKey: key)
    return min(cap, output.read() ?? 0)
  }
}
