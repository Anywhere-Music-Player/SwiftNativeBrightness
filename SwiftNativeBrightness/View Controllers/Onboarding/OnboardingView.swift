import ServiceManagement
import SwiftUI

struct OnboardingView: View {
  let close: () -> Void
  @State private var login = SMAppService.mainApp.status == .enabled
  @State private var needsPermission = false

  static func makeWindow() -> NSWindowController {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 620, height: 650),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
    window.title = "SwiftNativeBrightness"
    window.isReleasedWhenClosed = false
    let host = NSHostingController(rootView: Self { [weak window] in window?.close() })
    host.sizingOptions = []
    window.contentViewController = host
    window.contentMinSize = NSSize(width: 490, height: 420)
    return NSWindowController(window: window)
  }

  private func refresh() {
    self.login = SMAppService.mainApp.status == .enabled
    let brightness = prefs.integer(forKey: PrefKey.keyboardBrightness.rawValue)
    let volume = prefs.integer(forKey: PrefKey.keyboardVolume.rawValue)
    let required = [KeyboardBrightness.media.rawValue, KeyboardBrightness.both.rawValue].contains(brightness)
      || [KeyboardVolume.media.rawValue, KeyboardVolume.both.rawValue].contains(volume)
    self.needsPermission = required && !MediaKeyTapManager.readPrivileges(prompt: false)
  }

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(spacing: 18) {
          Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 80, height: 80)
          Text("onboarding.welcome").font(.title.bold())
          Text("onboarding.description").multilineTextAlignment(.center)
          GroupBox {
            VStack(alignment: .leading, spacing: 8) {
              Label("onboarding.login", systemImage: "person.crop.circle").font(.headline)
              Text("onboarding.loginHint").foregroundStyle(.secondary)
              Toggle("onboarding.loginToggle", isOn: Binding(get: { self.login }, set: {
                app.setStartAtLogin(enabled: $0)
                self.refresh()
              }))
            }.frame(maxWidth: .infinity, alignment: .leading).padding(10)
          }
          GroupBox {
            VStack(alignment: .leading, spacing: 10) {
              Label("onboarding.permissions", systemImage: "keyboard").font(.headline)
              HStack {
                self.key("sun.min", "onboarding.brightnessDown")
                self.key("sun.max", "onboarding.brightnessUp")
                self.key("speaker.slash", "onboarding.mute")
                self.key("speaker.wave.1", "onboarding.volumeDown")
                self.key("speaker.wave.3", "onboarding.volumeUp")
              }
              Text("onboarding.permissionsHint").foregroundStyle(.secondary)
              HStack {
                Button("onboarding.openSettings") { MediaKeyTapManager.openAccessibilitySettings() }
                if !self.needsPermission { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
              }
            }.padding(10)
          }
        }.padding(24)
      }
      Divider()
      Button("onboarding.finish", action: self.close)
        .buttonStyle(.borderedProminent).keyboardShortcut(.defaultAction).padding()
    }
    .onAppear(perform: self.refresh)
    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in self.refresh() }
  }

  private func key(_ symbol: String, _ title: LocalizedStringKey) -> some View {
    VStack {
      Image(systemName: symbol)
      Text(title).font(.caption).multilineTextAlignment(.center)
    }.frame(maxWidth: .infinity)
  }
}
