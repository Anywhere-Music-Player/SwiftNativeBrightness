import SwiftUI

struct VolumeLimiterSettingsView: View {
  @ObservedObject var limiter: VolumeLimiter

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Toggle("Limit volume by output", isOn: Binding(get: { self.limiter.enabled }, set: self.limiter.setEnabled))
      if self.limiter.enabled {
        ForEach(self.limiter.limits) { limit in
          VStack(alignment: .leading, spacing: 2) {
            HStack {
              Text(self.limiter.outputs.first { $0.id == limit.id }?.name ?? limit.name)
                .lineLimit(1).truncationMode(.middle)
              if self.limiter.currentID == limit.id {
                Text("Current output").foregroundStyle(.secondary).font(.caption)
              }
            }
            HStack {
              Slider(value: Binding(
                get: { Double(self.limiter.limits.first { $0.id == limit.id }?.percent ?? limit.percent) },
                set: { self.limiter.setLimit(for: limit.id, percent: Int($0.rounded())) }
              ), in: 0 ... 100, step: 1)
                .accessibilityLabel(Text("Maximum volume for \(limit.name)"))
                .accessibilityValue(Text("\(limit.percent)%"))
              Text("\(limit.percent)%").monospacedDigit().frame(width: 44, alignment: .trailing)
              Button {
                self.limiter.removeLimit(for: limit.id)
              } label: {
                Image(systemName: "minus.circle")
              }
              .buttonStyle(.borderless)
              .accessibilityLabel(Text("Remove limit for \(limit.name)"))
              .help("Remove limit")
            }
          }
        }
        Menu("Add Output…") {
          if self.availableOutputs.isEmpty {
            Text("No additional outputs with adjustable volume")
          }
          ForEach(self.availableOutputs) { output in
            Button(output.name) {
              self.limiter.setLimit(for: output.id, percent: Int(((output.read() ?? 1) * 100).rounded()))
            }
          }
        }
        .fixedSize()
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .fixedSize(horizontal: false, vertical: true)
  }

  private var availableOutputs: [VolumeOutput] {
    self.limiter.outputs.filter { output in !self.limiter.limits.contains { $0.id == output.id } }
  }
}
