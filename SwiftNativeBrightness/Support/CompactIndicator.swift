import Cocoa
import SwiftUI

/// One passive window follows the display being adjusted, including when the key is held.
final class CompactIndicator {
  private let panel: NSPanel
  private let host: NSHostingView<IndicatorContent>
  private var dismissal: DispatchWorkItem?

  init() {
    let size = IndicatorContent.size
    self.host = NSHostingView(rootView: IndicatorContent(image: .brightness, level: 0))
    self.panel = NSPanel(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: true)
    self.panel.isOpaque = false
    self.panel.backgroundColor = .clear
    self.panel.hasShadow = false
    self.panel.ignoresMouseEvents = true
    self.panel.hidesOnDeactivate = false
    self.panel.isReleasedWhenClosed = false
    self.panel.level = .statusBar
    self.panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
    self.panel.contentView = self.host
    self.panel.setContentSize(size)
  }

  func show(on display: CGDirectDisplayID, image: OSDImage, level: Float?) {
    guard let screen = NSScreen.screens.first(where: { $0.displayID == display }) ?? NSScreen.main else { return }
    self.dismissal?.cancel()
    self.host.rootView = IndicatorContent(image: image, level: level)
    let area = screen.visibleFrame
    self.panel.setFrameTopLeftPoint(NSPoint(x: area.maxX - self.panel.frame.width - 12, y: area.maxY - 8))
    self.panel.orderFrontRegardless()
    let dismissal = DispatchWorkItem { [weak self] in self?.hide() }
    self.dismissal = dismissal
    DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: dismissal)
  }

  func hide() {
    self.dismissal?.cancel()
    self.dismissal = nil
    self.panel.orderOut(nil)
  }
}
