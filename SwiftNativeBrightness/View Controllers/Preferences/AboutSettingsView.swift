import SwiftUI

struct AboutSettingsView: View {
  private var version: String {
    let info = Bundle.main.infoDictionary
    let version = info?["CFBundleShortVersionString"] as? String ?? "?"
    let build = info?["CFBundleVersion"] as? String ?? "?"
    return "\(String(localized: "Version")) \(version)  \(String(localized: "Build")) \(build)"
  }

  var body: some View {
    VStack(spacing: 14) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 112, height: 112)
      Text("about.name").font(.largeTitle.bold())
      Text(self.version).foregroundStyle(.secondary).textSelection(.enabled)
      Text(verbatim: "Volodymyr Klymenko")
      HStack {
        Button("about.updates") { app.checkForUpdates(nil) }
        Link("about.issue", destination: AppDelegate.projectURL.appendingPathComponent("issues/new/choose"))
          .buttonStyle(.bordered)
      }
      .padding(.vertical, 8)
      Link("GitHub repository", destination: AppDelegate.projectURL)
      Link("about.contributors", destination: AppDelegate.projectURL.appendingPathComponent("graphs/contributors"))
    }
    .multilineTextAlignment(.center)
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
  }
}
