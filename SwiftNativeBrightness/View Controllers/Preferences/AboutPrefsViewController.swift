//  Copyright © MonitorControl. @JoniVR, @theOneyouseek, @waydabber and others

import Cocoa

class AboutPrefsViewController: NSViewController {
  @IBOutlet var versionLabel: NSTextField!

  override func viewDidLoad() {
    super.viewDidLoad()
    self.setAppInfo()
  }

  @IBAction func checkForUpdates(sender: NSButton) {
    app.checkForUpdates(sender)
  }

  @IBAction func reportIssue(_: NSButton) {
    NSWorkspace.shared.open(AppDelegate.projectURL.appendingPathComponent("issues/new/choose"))
  }

  @IBAction func openWebPage(_: NSButton) {
    if let url = URL(string: "https://github.com/Anywhere-Music-Player/SwiftNativeBrightness") {
      NSWorkspace.shared.open(url)
    }
  }

  @IBAction func openContributorsPage(_: NSButton) {
    if let url = URL(string: "https://github.com/Anywhere-Music-Player/SwiftNativeBrightness/graphs/contributors") {
      NSWorkspace.shared.open(url)
    }
  }

  func setAppInfo() {
    let versionName = NSLocalizedString("Version", comment: "Version")
    let buildName = NSLocalizedString("Build", comment: "Build")
    let versionNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") ?? "error"
    let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") ?? "error"

    self.versionLabel.stringValue = "\(versionName) \(versionNumber) \(buildName) \(buildNumber)"
  }
}
