import AudioToolbox
import Combine
import os.log
import SimplyCoreAudio

extension VolumeOutput {
  static func observeOutputChanges(_ changed: @escaping () -> Void) -> AnyCancellable? {
    let system = AudioObjectID(kAudioObjectSystemObject)
    var address = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertySelectorWildcard,
                                             mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    let listener: AudioObjectPropertyListenerBlock = { count, changes in
      // Core Audio can deliver the device list and default route in one batch.
      if UnsafeBufferPointer(start: changes, count: Int(count)).contains(where: {
        $0.mSelector == kAudioHardwarePropertyDevices || $0.mSelector == kAudioHardwarePropertyDefaultOutputDevice
      }) { changed() }
    }
    guard AudioObjectAddPropertyListenerBlock(system, &address, .main, listener) == noErr else { return nil }
    return AnyCancellable { AudioObjectRemovePropertyListenerBlock(system, &address, .main, listener) }
  }

  init?(device: AudioDevice) {
    var volume = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
                                            mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    var writable = DarwinBoolean(false)
    guard let uid = device.uid, !uid.isEmpty,
          AudioObjectIsPropertySettable(device.id, &volume, &writable) == noErr, writable.boolValue,
          device.virtualMainVolume(scope: .output) != nil else { return nil }

    var mute = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute, mScope: kAudioObjectPropertyScopeOutput,
                                          mElement: kAudioObjectPropertyElementMain)
    var muteWritable = DarwinBoolean(false)
    let hasMute = AudioObjectIsPropertySettable(device.id, &mute, &muteWritable) == noErr && muteWritable.boolValue
    self.init(id: uid, name: device.name, read: { device.virtualMainVolume(scope: .output) }, write: { value in
      let success = device.setVirtualMainVolume(value, scope: .output)
      if !success { os_log("Unable to set the output volume limit on %{public}@", type: .error, device.name) }
      return success
    }, readMute: {
      hasMute ? device.isMuted(channel: 0, scope: .output) : nil
    }, setMute: { muted in
      hasMute && device.setMute(muted, channel: 0, scope: .output)
    }, observe: { changed in
      var address = AudioObjectPropertyAddress(mSelector: kAudioObjectPropertySelectorWildcard,
                                               mScope: kAudioObjectPropertyScopeWildcard, mElement: kAudioObjectPropertyElementWildcard)
      let listener: AudioObjectPropertyListenerBlock = { count, changes in
        let affectsVolume = UnsafeBufferPointer(start: changes, count: Int(count)).contains { property in
          property.mScope != kAudioObjectPropertyScopeInput &&
            (property.mSelector == kAudioDevicePropertyVolumeScalar || property.mSelector == kAudioHardwareServiceDeviceProperty_VirtualMainVolume)
        }
        if affectsVolume { changed() }
      }
      let status = AudioObjectAddPropertyListenerBlock(device.id, &address, .main, listener)
      guard status == noErr else {
        os_log("Unable to observe output volume changes (%d)", type: .error, status)
        let timer = Timer(timeInterval: 0.25, repeats: true) { _ in changed() }
        RunLoop.main.add(timer, forMode: .common)
        return AnyCancellable { timer.invalidate() }
      }
      return AnyCancellable { AudioObjectRemovePropertyListenerBlock(device.id, &address, .main, listener) }
    })
  }
}
