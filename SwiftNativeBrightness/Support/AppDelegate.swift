//  Copyright © MonitorControl. @JoniVR, @theOneyouseek, @waydabber and others

import AVFoundation
import Cocoa
import Combine
import Foundation
import MediaKeyTap
import os.log
import ServiceManagement
import SimplyCoreAudio

class AppDelegate: NSObject, NSApplicationDelegate {
  let statusItem: NSStatusItem = {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    item.behavior = .removalAllowed
    return item
  }()

  var mediaKeyTap = MediaKeyTapManager()
  var keyboardShortcuts = KeyboardShortcutsManager()
  let coreAudio = SimplyCoreAudio()
  lazy var volumeLimiter = VolumeLimiter(defaults: prefs, defaultOutputID: { [weak self] in
    self?.coreAudio.defaultOutputDevice?.uid
  })
  private var requestedLimiterAccess = false
  private var outputObserver: AnyCancellable?
  var accessibilityObserver: NSObjectProtocol!
  var statusItemObserver: NSObjectProtocol!
  var statusItemVisibilityChangedByUser = true
  var reconfigureID: Int = 0 // dispatched reconfigure command ID
  var sleepID: Int = 0 // sleep event ID
  var safeMode = false
  var jobRunning = false
  var startupActionWriteCounter: Int = 0
  var audioPlayer: AVAudioPlayer?

  lazy var settingsWindowController = ModernSettingsWindowController()

  func applicationDidFinishLaunching(_: Notification) {
    app = self
    DiagnosticLog.shared.record("App started version=\(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown")")
    self.subscribeEventListeners()
    self.showSafeModeAlertIfNeeded()
    if !prefs.bool(forKey: PrefKey.appAlreadyLaunched.rawValue) {
      self.showOnboardingWindow()
    } else {
      self.checkPermissions()
    }
    self.setPrefsBuildNumber()
    self.setDefaultPrefs()
    self.volumeLimiter.reloadSettings()
    self.volumeLimiter.keyboardRoutingChanged = { [weak self] in
      self?.updateMediaKeyTap()
    }
    self.refreshVolumeOutputs()
    self.setMenu()
    CGDisplayRegisterReconfigurationCallback({ _, _, _ in app.displayReconfigured() }, nil)
    self.configure(firstrun: true)
    DisplayManager.shared.createGammaActivityEnforcer()
  }

  static let projectURL = URL(string: "https://github.com/Anywhere-Music-Player/SwiftNativeBrightness")!

  @objc func checkForUpdates(_: Any?) {
    menu?.cancelTrackingWithoutAnimation()
    RunLoop.main.perform(inModes: [.default]) {
      NSWorkspace.shared.open(Self.projectURL.appendingPathComponent("releases"))
    }
  }

  @objc func quitClicked(_: AnyObject) {
    os_log("Quit clicked", type: .info)
    menu.closeMenu()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
      NSApplication.shared.terminate(self)
    }
  }

  private weak var settingsWindowAwaitingActivation: NSWindow?

  @objc func prefsClicked(_: AnyObject) {
    os_log("Settings clicked", type: .info)
    // Request activation while still handling the user's menu action.
    NSApp.activate()
    menu?.cancelTrackingWithoutAnimation()
    // A main-queue block can run during menu tracking. Use the default mode
    // so the menu has finished restoring the previously active application.
    RunLoop.main.perform(inModes: [.default]) {
      guard let window = self.settingsWindowController.window else { return }
      window.collectionBehavior.remove(.canJoinAllSpaces)
      window.collectionBehavior.formUnion([.moveToActiveSpace, .fullScreenAuxiliary])
      self.settingsWindowController.show()
      if window.isMiniaturized {
        window.deminiaturize(self)
      }
      self.settingsWindowAwaitingActivation = window
      window.makeKeyAndOrderFront(self)
      window.orderFrontRegardless()
      NSApp.activate()
      if NSApp.isActive {
        self.focusSettingsAfterActivation()
      }
    }
  }

  func applicationDidBecomeActive(_: Notification) {
    self.focusSettingsAfterActivation()
  }

  private func focusSettingsAfterActivation() {
    guard let window = self.settingsWindowAwaitingActivation else { return }
    self.settingsWindowAwaitingActivation = nil
    guard window.isVisible else { return }
    window.makeKeyAndOrderFront(self)
    window.orderFrontRegardless()
  }

  private func currentReopenSenderBundleIdentifier() -> String? {
    guard let event = NSAppleEventManager.shared().currentAppleEvent else { return nil }
    if let pid = event.attributeDescriptor(forKeyword: keySenderPIDAttr)?.int32Value,
       let sender = NSRunningApplication(processIdentifier: pid_t(pid))
    {
      return sender.bundleIdentifier
    }
    if let pid = event.attributeDescriptor(forKeyword: keyAddressAttr)?.coerce(toDescriptorType: typeKernelProcessID)?.int32Value,
       let sender = NSRunningApplication(processIdentifier: pid_t(pid))
    {
      return sender.bundleIdentifier
    }
    return nil
  }

  func applicationShouldHandleReopen(_: NSApplication, hasVisibleWindows _: Bool) -> Bool {
    guard let senderBundleIdentifier = self.currentReopenSenderBundleIdentifier()?.lowercased(),
          !senderBundleIdentifier.contains("workflow"), !senderBundleIdentifier.contains("shortcut")
    else { return false }
    self.prefsClicked(self)
    return false
  }

  func applicationWillTerminate(_: Notification) {
    os_log("Goodbye!", type: .info)
    DiagnosticLog.shared.record("App stopped")
    DiagnosticLog.shared.flush()
    DisplayManager.shared.resetSwBrightnessForAllDisplays(noPrefSave: true)
    self.updateStatusItemVisibility(true)
  }

  private func setPrefsBuildNumber() {
    let currentBuildNumber = Int(Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1") ?? 1
    let previousBuildNumber: Int = (Int(prefs.string(forKey: PrefKey.buildNumber.rawValue) ?? "0") ?? 0)
    if self.safeMode || SettingsBuildCompatibility.shouldReset(previousBuild: previousBuildNumber, currentBuild: currentBuildNumber), let bundleID = Bundle.main.bundleIdentifier {
      if !self.safeMode {
        let alert = NSAlert()
        alert.messageText = String(localized: "Incompatible previous version", comment: "Shown in the alert dialog")
        alert.informativeText = String(localized: "Settings for an incompatible previous app version detected. Default settings are reloaded.", comment: "Shown in the alert dialog")
        alert.runModal()
      }
      prefs.removePersistentDomain(forName: bundleID)
    }
    prefs.set(currentBuildNumber, forKey: PrefKey.buildNumber.rawValue)
  }

  func setDefaultPrefs() {
    let oldIndicatorKey = "showCenteredVolumeLimitIndicator"
    if let oldValue = prefs.object(forKey: oldIndicatorKey) as? Bool {
      if prefs.object(forKey: PrefKey.indicatorStyle.rawValue) == nil {
        prefs.set((oldValue ? IndicatorStyle.classic : .compact).rawValue, forKey: PrefKey.indicatorStyle.rawValue)
      }
      prefs.removeObject(forKey: oldIndicatorKey)
    }
    prefs.register(defaults: [
      PrefKey.showDisplayResolution.rawValue: true,
      PrefKey.showSystemControls.rawValue: true,
      PrefKey.showNightShiftTemperature.rawValue: true,
    ])
    if !prefs.bool(forKey: PrefKey.appAlreadyLaunched.rawValue) {
      // Only settings that are not false, 0 or "" by default are set here. Assumes pre-wiped database.
      prefs.set(true, forKey: PrefKey.appAlreadyLaunched.rawValue)
    }
  }

  @objc func displayReconfigured() {
    DisplayManager.shared.resetSwBrightnessForAllDisplays(noPrefSave: true)
    CGDisplayRestoreColorSyncSettings()
    self.reconfigureID += 1
    self.updateMediaKeyTap()
    os_log("Bumping reconfigureID to %{public}@", type: .info, String(self.reconfigureID))
    _ = DisplayManager.shared.destroyAllShades()
    if self.sleepID == 0 {
      let dispatchedReconfigureID = self.reconfigureID
      os_log("Display to be reconfigured with reconfigureID %{public}@", type: .info, String(dispatchedReconfigureID))
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        self.configure(dispatchedReconfigureID: dispatchedReconfigureID)
      }
    }
  }

  func configure(dispatchedReconfigureID: Int = 0, firstrun: Bool = false) {
    guard self.sleepID == 0, dispatchedReconfigureID == self.reconfigureID else {
      return
    }
    os_log("Request for configuration with reconfigreID %{public}@", type: .info, String(dispatchedReconfigureID))
    self.reconfigureID = 0
    DisplayManager.shared.gammaInterferenceCounter = 0
    DisplayManager.shared.configureDisplays()
    DisplayManager.shared.addDisplayCounterSuffixes()
    DisplayManager.shared.updateArm64AVServices()
    DisplayManager.shared.prepareDisplayBrightness()
    if firstrun && prefs.integer(forKey: PrefKey.startupAction.rawValue) != StartupAction.write.rawValue {
      DisplayManager.shared.resetSwBrightnessForAllDisplays(prefsOnly: true)
    }
    DisplayManager.shared.setupOtherDisplays()
    self.updateMenusAndKeys()
    if !firstrun || prefs.integer(forKey: PrefKey.startupAction.rawValue) == StartupAction.write.rawValue {
      DisplayManager.shared.restoreSwBrightnessForAllDisplays(async: !prefs.bool(forKey: PrefKey.disableSmoothBrightness.rawValue))
    }
    NotificationCenter.default.post(name: .displaySettingsChanged, object: nil)
    self.job(start: true)
  }

  func updateMenusAndKeys() {
    menu.updateMenus()
    self.keyboardShortcuts.updateRegistrations()
    self.updateMediaKeyTap()
  }

  func checkPermissions() {
    let permissionsRequired: Bool = self.volumeLimiter.limitsCurrentOutput || [KeyboardVolume.media.rawValue, KeyboardVolume.both.rawValue].contains(prefs.integer(forKey: PrefKey.keyboardVolume.rawValue)) || [KeyboardBrightness.media.rawValue, KeyboardBrightness.both.rawValue].contains(prefs.integer(forKey: PrefKey.keyboardBrightness.rawValue))
    if permissionsRequired, !MediaKeyTapManager.readPrivileges(prompt: false) {
      self.requestedLimiterAccess = true
      MediaKeyTapManager.showShortcutPermissionAlert()
    }
  }

  private func subscribeEventListeners() {
    self.outputObserver = VolumeOutput.observeOutputChanges { [weak self] in self?.refreshAudioRouting() }
    var audioNotifications: [Notification.Name] = [.deviceNameDidChange]
    if self.outputObserver == nil { audioNotifications += [.defaultOutputDeviceChanged, .deviceListChanged] }
    for name in audioNotifications {
      NotificationCenter.default.addObserver(self, selector: #selector(self.audioDeviceChanged), name: name, object: nil)
    }
    DistributedNotificationCenter.default.addObserver(self, selector: #selector(self.displayReconfigured), name: NSNotification.Name(rawValue: kColorSyncDisplayDeviceProfilesNotification.takeRetainedValue() as String), object: nil) // ColorSync change
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(self.sleepNotification), name: NSWorkspace.screensDidSleepNotification, object: nil) // sleep and wake listeners
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(self.wakeNotification), name: NSWorkspace.screensDidWakeNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(self.sleepNotification), name: NSWorkspace.willSleepNotification, object: nil)
    NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(self.wakeNotification), name: NSWorkspace.didWakeNotification, object: nil)
    _ = DistributedNotificationCenter.default().addObserver(forName: NSNotification.Name(rawValue: NSNotification.Name.accessibilityApi.rawValue), object: nil, queue: nil) { _ in DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.updateMediaKeyTap() } } // listen for accessibility status changes
    self.statusItemObserver = self.statusItem.observe(\.isVisible, options: [.old, .new]) { _, _ in self.statusItemVisibilityChanged() }
  }

  @objc private func sleepNotification() {
    self.sleepID += 1
    os_log("Sleeping with sleep %{public}@", type: .info, String(self.sleepID))
    self.updateMediaKeyTap()
  }

  @objc private func wakeNotification() {
    self.refreshVolumeOutputs()
    if self.sleepID != 0 {
      os_log("Waking up from sleep %{public}@", type: .info, String(self.sleepID))
      let dispatchedSleepID = self.sleepID
      DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { // Some displays take time to recover...
        self.soberNow(dispatchedSleepID: dispatchedSleepID)
      }
    }
  }

  private func soberNow(dispatchedSleepID: Int) {
    if self.sleepID == dispatchedSleepID {
      os_log("Sober from sleep %{public}@", type: .info, String(self.sleepID))
      self.sleepID = 0
      if self.reconfigureID != 0 {
        let dispatchedReconfigureID = self.reconfigureID
        os_log("Displays need reconfig after sober with reconfigureID %{public}@", type: .info, String(dispatchedReconfigureID))
        self.configure(dispatchedReconfigureID: dispatchedReconfigureID)
      } else if Arm64DDC.isArm64 {
        os_log("Displays don't need reconfig after sober but might need AVServices update", type: .info)
        DisplayManager.shared.updateArm64AVServices()
        self.job(start: true)
      }
      self.startupActionWriteRepeatAfterSober()
      self.updateMediaKeyTap()
    }
  }

  private func startupActionWriteRepeatAfterSober(dispatchedCounter: Int = 0) {
    let counter = dispatchedCounter == 0 ? 10 : dispatchedCounter
    self.startupActionWriteCounter = dispatchedCounter == 0 ? counter : self.startupActionWriteCounter
    guard prefs.integer(forKey: PrefKey.startupAction.rawValue) == StartupAction.write.rawValue, self.startupActionWriteCounter == counter else {
      return
    }
    os_log("Sober write action repeat for DDC - %{public}@", type: .info, String(counter))
    DisplayManager.shared.restoreOtherDisplays()
    self.startupActionWriteCounter = counter - 1
    if counter > 1 {
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
        self.startupActionWriteRepeatAfterSober(dispatchedCounter: counter - 1)
      }
    }
  }

  private func job(start: Bool = false) {
    guard !(self.jobRunning && start) else {
      return
    }
    if self.sleepID == 0, self.reconfigureID == 0 {
      if !self.jobRunning {
        os_log("SwiftNativeBrightness job started.", type: .info)
        self.jobRunning = true
      }
      var refreshedSomething = false
      for display in DisplayManager.shared.displays {
        let delta = display.refreshBrightness()
        if delta != 0 {
          refreshedSomething = true
          if prefs.bool(forKey: PrefKey.enableBrightnessSync.rawValue) {
            for targetDisplay in DisplayManager.shared.displays where targetDisplay != display {
              os_log("Updating delta from display %{public}@ to display %{public}@", type: .info, String(display.identifier), String(targetDisplay.identifier))
              let newValue = max(0, min(1, targetDisplay.getBrightness() + delta))
              _ = targetDisplay.setBrightness(newValue)
              if let slider = targetDisplay.sliderHandler[.brightness] {
                slider.setValue(newValue, displayID: targetDisplay.identifier)
              }
            }
          }
        }
      }
      let nextRefresh = refreshedSomething ? 0.1 : 1.0
      DispatchQueue.main.asyncAfter(deadline: .now() + nextRefresh) {
        self.job()
      }
    } else {
      self.jobRunning = false
      os_log("SwiftNativeBrightness job died because of sleep or reconfiguration.", type: .info)
    }
  }

  func handleListenForChanged() {
    self.checkPermissions()
    self.updateMediaKeyTap()
  }

  func settingsReset() {
    os_log("Resetting all settings.")
    DisplayManager.shared.resetSwBrightnessForAllDisplays()
    if let bundleID = Bundle.main.bundleIdentifier {
      prefs.removePersistentDomain(forName: bundleID)
    }
    app.updateStatusItemVisibility(true)
    self.setDefaultPrefs()
    self.volumeLimiter.reloadSettings()
    self.checkPermissions()
    self.updateMediaKeyTap()
    self.configure(firstrun: true)
  }

  @objc func audioDeviceChanged() {
    DispatchQueue.main.async { self.refreshAudioRouting() }
  }

  private func refreshAudioRouting() {
    if let device = self.coreAudio.defaultOutputDevice {
      os_log("Current output device: %{public}@, adjustable volume: %{public}@", type: .info, device.name, device.canSetVirtualMainVolume(scope: .output).description)
    }
    self.refreshVolumeOutputs()
    self.updateMediaKeyTap()
  }

  private func refreshVolumeOutputs() {
    self.volumeLimiter.refreshOutputs(self.coreAudio.allOutputDevices.compactMap(VolumeOutput.init(device:)))
  }

  func updateMediaKeyTap() {
    if self.volumeLimiter.limitsCurrentOutput, !self.requestedLimiterAccess {
      self.requestedLimiterAccess = true
      _ = MediaKeyTapManager.readPrivileges(prompt: true)
    }
    MediaKeyTap.useAlternateBrightnessKeys = !prefs.bool(forKey: PrefKey.disableAltBrightnessKeys.rawValue)
    self.mediaKeyTap.updateMediaKeyTap()
  }

  func setStartAtLogin(enabled: Bool) {
    do {
      let service = SMAppService.mainApp
      if enabled {
        if service.status != .enabled, service.status != .requiresApproval {
          try service.register()
        }
        if service.status == .requiresApproval {
          SMAppService.openSystemSettingsLoginItems()
        }
      } else {
        if service.status != .notRegistered {
          try service.unregister()
        }
      }
    } catch {
      os_log("Unable to change launch at login: %{public}@", type: .error, error.localizedDescription)
      NSAlert(error: error).runModal()
    }
  }

  func getSystemSettings() -> [String: AnyObject]? {
    var propertyListFormat = PropertyListSerialization.PropertyListFormat.xml
    let plistPath = NSString(string: "~/Library/Preferences/.GlobalPreferences.plist").expandingTildeInPath
    guard let plistXML = FileManager.default.contents(atPath: plistPath) else {
      return nil
    }
    do {
      return try PropertyListSerialization.propertyList(from: plistXML, options: .mutableContainersAndLeaves, format: &propertyListFormat) as? [String: AnyObject]
    } catch {
      os_log("Error reading system prefs plist: %{public}@", type: .info, error.localizedDescription)
      return nil
    }
  }

  func macOS10() -> Bool {
    if !DEBUG_MACOS10 {
      return false
    } else {
      return true
    }
  }

  func playVolumeChangedSound() {
    guard let settings = app.getSystemSettings(), let hasSoundEnabled = settings["com.apple.sound.beep.feedback"] as? Int, hasSoundEnabled == 1 else {
      return
    }
    do {
      self.audioPlayer = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff"))
      self.audioPlayer?.volume = 1
      self.audioPlayer?.play()
    } catch {
      os_log("%{public}@", type: .error, error.localizedDescription)
    }
  }

  private func setMenu() {
    menu = MenuHandler()
    menu.delegate = menu
    self.statusItem.button?.image = NSImage(named: "status")
    self.statusItem.menu = menu
  }

  private func showSafeModeAlertIfNeeded() {
    if NSEvent.modifierFlags.contains(NSEvent.ModifierFlags.shift) {
      self.safeMode = true
      let alert = NSAlert()
      alert.messageText = String(localized: "Safe Mode Activated", comment: "Shown in the alert dialog")
      alert.informativeText = String(localized: "Shift was pressed during launch. SwiftNativeBrightness started in safe mode. Default settings are reloaded, DDC read is blocked.", comment: "Shown in the alert dialog")
      alert.runModal()
    }
  }

  private var onboardingWindow: NSWindowController?

  private func showOnboardingWindow() {
    let controller = OnboardingView.makeWindow()
    self.onboardingWindow = controller
    controller.window?.center()
    controller.showWindow(self)
    NSApp.activate(ignoringOtherApps: true)
  }

  private func statusItemVisibilityChanged() {
    if !self.statusItem.isVisible, self.statusItemVisibilityChangedByUser {
      prefs.set(MenuIcon.hide.rawValue, forKey: PrefKey.menuIcon.rawValue)
    }
  }

  func updateStatusItemVisibility(_ visible: Bool) {
    self.statusItemVisibilityChangedByUser = false
    self.statusItem.isVisible = visible
    self.statusItemVisibilityChangedByUser = true
  }
}
