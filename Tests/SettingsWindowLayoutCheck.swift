import AppKit
import SwiftUI

@main
struct SettingsWindowLayoutCheck {
  static func main() {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let suite = "SwiftNativeBrightness.WindowTests.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    let controller = SettingsSplitViewController(
      preferences: SettingsPreferences(defaults: defaults),
      pageContent: { page in AnyView(Form { Text(page.title) }.formStyle(.grouped)) },
      resetSettings: {}, quitApplication: {}
    )
    let name = "SwiftNativeBrightness.WindowTests.\(UUID().uuidString)"
    let oldWindow = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 180, height: 100), styleMask: [.titled], backing: .buffered, defer: false)
    oldWindow.saveFrame(usingName: name)
    let window = SettingsWindow(content: controller, autosaveName: name)
    defer {
      window.close()
      NSWindow.removeFrame(usingName: name)
      defaults.removePersistentDomain(forName: suite)
    }
    func settle() {
      RunLoop.main.run(until: Date().addingTimeInterval(0.15))
      window.contentView?.layoutSubtreeIfNeeded()
    }
    func checkViewport() {
      let page = controller.splitViewItems[1].viewController.children[0].view
      let rect = page.convert(page.bounds, to: nil)
      precondition(rect.maxY <= window.contentLayoutRect.maxY + 1, "Page overlaps toolbar")
      precondition(rect.minY >= window.contentLayoutRect.minY - 1, "Page extends below window")
      let sidebar = controller.splitViewItems[0].viewController.children[0].view
      let sidebarRect = sidebar.convert(sidebar.bounds, to: nil)
      precondition(sidebarRect.maxY <= window.contentLayoutRect.maxY + 1, "Sidebar overlaps toolbar")
    }
    settle()
    precondition(window.frame.width >= 940 && window.frame.height >= 560, "Tiny saved frame was restored")
    window.setContentSize(SettingsWindow.defaultContentSize)
    window.orderBack(nil)
    settle()
    for _ in 0 ..< 2 {
      for page in SettingsPage.allCases {
        precondition(NSImage(systemSymbolName: page.symbol, accessibilityDescription: nil) != nil,
                     "Missing sidebar icon for \(page)")
        let frame = window.frame
        controller.navigation.selection = page
        settle()
        precondition(window.frame == frame, "Switching to \(page) changed the window frame")
        checkViewport()
        if page == .displays {
          precondition(controller.splitViewItems[1].viewController.children[0] is NSHostingController<AnyView>, "Displays must be hosted directly")
        }
      }
    }
    window.setContentSize(NSSize(width: 1100, height: 800))
    settle()
    checkViewport()
    precondition(!controller.splitViewItems[0].canCollapse, "Sidebar must remain visible")
    precondition(window.toolbar?.items.contains(where: { $0.itemIdentifier == .toggleSidebar }) == false, "Unexpected sidebar toggle")
    window.setContentSize(SettingsWindow.minimumContentSize)
    settle()
    precondition(!controller.splitViewItems[0].isCollapsed, "Resizing hid the sidebar")
    checkViewport()
    print("PASS: tiny frame recovery, \(SettingsPage.allCases.count * 2) page transitions without resizing, toolbar/sidebar safe areas, direct SwiftUI hosting, resize and persistent sidebar without toggle.")
  }
}
