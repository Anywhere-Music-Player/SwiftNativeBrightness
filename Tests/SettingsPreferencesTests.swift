import Combine
@testable import SettingsModel
import XCTest

final class SettingsPreferencesTests: XCTestCase {
  private var defaults: UserDefaults!
  private var suite: String!

  override func setUp() {
    super.setUp()
    self.suite = "SwiftNativeBrightness.SettingsTests.\(UUID().uuidString)"
    self.defaults = UserDefaults(suiteName: self.suite)!
  }

  override func tearDown() {
    self.defaults.removePersistentDomain(forName: self.suite)
    super.tearDown()
  }

  func testLegacyCustomPollingCountsDisableReadsUnlessPositive() {
    let key = PrefKey.pollingCount.rawValue + "(Test@1)"
    for (stored, expected) in [(Int.min, 0), (-1, 0), (0, 0), (7, 7)] {
      self.defaults.set(stored, forKey: key)
      let attempts = PollingMode.readAttempts(mode: PollingMode.custom.rawValue, customCount: self.defaults.integer(forKey: key))
      XCTAssertEqual(attempts, expected)
    }
  }

  func testPollingPresetsAndUnknownModeIgnoreCustomCount() {
    for (mode, expected) in [(-2, 0), (-1, 1), (0, 5), (1, 20), (99, 0)] {
      XCTAssertEqual(PollingMode.readAttempts(mode: mode, customCount: 7), expected)
    }
  }

  func testExistingValuesAndInvertedPreferencesArePreserved() {
    self.defaults.set(true, forKey: PrefKey.disableSmoothBrightness.rawValue)
    self.defaults.set(false, forKey: PrefKey.showSystemControls.rawValue)
    self.defaults.register(defaults: [PrefKey.showSystemControls.rawValue: true])
    let model = SettingsPreferences(defaults: self.defaults)
    XCTAssertFalse(model.boolean(.disableSmoothBrightness, inverted: true).wrappedValue)
    XCTAssertFalse(model.boolean(.showSystemControls).wrappedValue)
    model.boolean(.disableSmoothBrightness, inverted: true).wrappedValue = true
    XCTAssertFalse(self.defaults.bool(forKey: PrefKey.disableSmoothBrightness.rawValue))
  }

  func testBooleanRunsItsEffectOnceAfterStoringTheNewValue() {
    var storedValues: [Bool] = []
    let model = SettingsPreferences(defaults: self.defaults, afterChange: { key in
      storedValues.append(self.defaults.bool(forKey: key.rawValue))
    })
    model.boolean(.allowZeroSwBrightness).wrappedValue = true
    model.boolean(.allowZeroSwBrightness).wrappedValue = true
    XCTAssertEqual(storedValues, [true])
  }

  func testMigratesSavedBacklightLevelOnceBeforeRestore() {
    let display = "(Test@1)"
    let brightness = PrefKey.brightness.rawValue + display
    self.defaults.set(100, forKey: "maxDDC16" + display)
    self.defaults.set(4, forKey: "combinedBrightnessSwitchingPoint" + display)
    self.defaults.set(0.875, forKey: "value16" + display)
    SettingsBuildCompatibility.migrateBrightness(in: self.defaults, displayID: display, usesDDC: true)
    XCTAssertEqual(self.defaults.float(forKey: brightness), 0.5)
    XCTAssertNil(self.defaults.object(forKey: "value16" + display))
    SettingsBuildCompatibility.migrateBrightness(in: self.defaults, displayID: display, usesDDC: true)
    XCTAssertEqual(self.defaults.float(forKey: brightness), 0.5)
  }

  func testMigrationPreservesHardwareMinimumAndIndependentBrightnessLevels() {
    let display = "(Test@1)"
    let brightness = PrefKey.brightness.rawValue + display
    self.defaults.set(100, forKey: "maxDDC16" + display)
    for (usesDDC, previouslyHardwareOnly, expected) in [(true, false, 0.0), (false, false, 0.25), (true, true, 0.25)] {
      self.defaults.removeObject(forKey: brightness)
      self.defaults.set(0.25, forKey: "value16" + display)
      self.defaults.set(previouslyHardwareOnly, forKey: "disableCombinedBrightness")
      SettingsBuildCompatibility.migrateBrightness(in: self.defaults, displayID: display, usesDDC: usesDDC)
      XCTAssertEqual(self.defaults.double(forKey: brightness), expected)
    }
  }

  func testPickerUsesExistingEnumValuesWithoutRepeatedEffects() {
    var effects: [PrefKey] = []
    let model = SettingsPreferences(defaults: self.defaults, afterChange: { effects.append($0) })
    model.integer(.multiSliders).wrappedValue = MultiSliders.combine.rawValue
    model.integer(.multiSliders).wrappedValue = MultiSliders.combine.rawValue
    XCTAssertEqual(self.defaults.integer(forKey: PrefKey.multiSliders.rawValue), 2)
    XCTAssertEqual(effects, [.multiSliders])
  }

  func testExternalChangesAndResetAreReadFromTheSameStore() {
    let model = SettingsPreferences(defaults: self.defaults)
    let binding = model.boolean(.enableSliderPercent)
    self.defaults.set(true, forKey: PrefKey.enableSliderPercent.rawValue)
    XCTAssertTrue(binding.wrappedValue)
    self.defaults.removePersistentDomain(forName: self.suite)
    XCTAssertFalse(binding.wrappedValue)
  }

  func testExternalPreferenceChangeNotifiesTheVisiblePage() {
    let model = SettingsPreferences(defaults: self.defaults)
    let changed = self.expectation(description: "Settings update after external preference change")
    let observation = model.objectWillChange.prefix(1).sink { changed.fulfill() }
    self.defaults.set(true, forKey: PrefKey.enableSliderPercent.rawValue)
    self.wait(for: [changed], timeout: 2)
    withExtendedLifetime(observation) {}
  }

  func testDisplayPollingDoesNotInvalidateSettings() {
    let model = SettingsPreferences(defaults: self.defaults)
    _ = model.boolean(.enableSliderPercent)
    let changed = self.expectation(description: "Display telemetry must not redraw Settings")
    changed.isInverted = true
    let observation = model.objectWillChange.prefix(1).sink { changed.fulfill() }
    for value in 0 ..< 20 {
      self.defaults.set(Float(value) / 20, forKey: "brightness(TestDisplay@1)")
      self.defaults.set(Float(value) / 20, forKey: "SwBrightness(TestDisplay@1)")
    }
    self.wait(for: [changed], timeout: 0.2)
    withExtendedLifetime(observation) {}
  }

  func testUnchangedPreferenceNotificationDoesNotInvalidateSettings() {
    let model = SettingsPreferences(defaults: self.defaults)
    _ = model.boolean(.enableSliderPercent)
    let changed = self.expectation(description: "Unchanged settings must not redraw")
    changed.isInverted = true
    let observation = model.objectWillChange.prefix(1).sink { changed.fulfill() }
    NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: self.defaults)
    self.wait(for: [changed], timeout: 0.2)
    withExtendedLifetime(observation) {}
  }

  func testExternalResetStillNotifiesAndRestoresRegisteredDefaults() {
    self.defaults.register(defaults: [PrefKey.showSystemControls.rawValue: true])
    self.defaults.set(false, forKey: PrefKey.showSystemControls.rawValue)
    let model = SettingsPreferences(defaults: self.defaults)
    let changed = self.expectation(description: "Reset must redraw Settings")
    let observation = model.objectWillChange.prefix(1).sink { changed.fulfill() }
    self.defaults.removePersistentDomain(forName: self.suite)
    self.wait(for: [changed], timeout: 2)
    XCTAssertTrue(model.boolean(.showSystemControls).wrappedValue)
    withExtendedLifetime(observation) {}
  }

  func testMenuVisibilityKeepsSavedAppleDisplayChoice() {
    self.defaults.set(false, forKey: PrefKey.hideAppleFromMenu.rawValue)
    let model = SettingsPreferences(defaults: self.defaults)
    model.boolean(.hideBrightness, inverted: true).wrappedValue = false
    XCTAssertFalse(self.defaults.bool(forKey: PrefKey.hideAppleFromMenu.rawValue))
    model.boolean(.hideBrightness, inverted: true).wrappedValue = true
    XCTAssertTrue(model.boolean(.hideAppleFromMenu, inverted: true).wrappedValue)
  }

  func testLoginFailureDoesNotShowEnabledAndPendingApprovalIsRefreshed() {
    var status = SettingsPreferences.LoginStatus.disabled
    var attempts: [Bool] = []
    let model = SettingsPreferences(defaults: self.defaults, readLoginStatus: { status }, changeLoginStatus: { attempts.append($0) })
    model.launchAtLogin.wrappedValue = true
    XCTAssertFalse(model.launchAtLogin.wrappedValue)
    status = .requiresApproval
    model.refreshLoginStatus()
    XCTAssertEqual(model.loginStatus, .requiresApproval)
    XCTAssertFalse(model.launchAtLogin.wrappedValue)
    status = .enabled
    model.refreshLoginStatus()
    XCTAssertTrue(model.launchAtLogin.wrappedValue)
    XCTAssertEqual(attempts, [true])
  }

  func testIndependentBuildNumbersPreserveSettingsOnLaunchAndUpgrade() {
    XCTAssertFalse(SettingsBuildCompatibility.shouldReset(previousBuild: 0, currentBuild: 1))
    XCTAssertFalse(SettingsBuildCompatibility.shouldReset(previousBuild: 1, currentBuild: 1))
    XCTAssertFalse(SettingsBuildCompatibility.shouldReset(previousBuild: 1, currentBuild: 2))
    XCTAssertFalse(SettingsBuildCompatibility.shouldReset(previousBuild: 2, currentBuild: 3))
    XCTAssertTrue(SettingsBuildCompatibility.shouldReset(previousBuild: 3, currentBuild: 2))
  }
}
