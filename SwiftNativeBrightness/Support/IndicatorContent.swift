import SwiftUI

enum OSDImage: Int64 {
  case brightness = 1
  case audioSpeaker = 3
  case audioSpeakerMuted = 4
  case contrast = 0
}

struct IndicatorContent: View {
  static let size = CGSize(width: 228, height: 46)

  let image: OSDImage
  let level: Float?

  private var symbol: String {
    switch self.image {
    case .brightness: return "sun.max.fill"
    case .contrast: return "circle.lefthalf.filled"
    case .audioSpeakerMuted: return "speaker.slash.fill"
    case .audioSpeaker:
      if let level, level < 0.34 { return "speaker.wave.1.fill" }
      if let level, level < 0.67 { return "speaker.wave.2.fill" }
      return "speaker.wave.3.fill"
    }
  }

  var body: some View {
    HStack(spacing: 10) {
      Image(systemName: self.symbol)
        .font(.system(size: 16, weight: .medium))
        .frame(width: 23)
      GeometryReader { geometry in
        ZStack(alignment: .leading) {
          Capsule().fill(.secondary.opacity(0.3))
          Capsule().fill(.primary).frame(width: geometry.size.width * CGFloat(self.level ?? 0))
        }
      }
      .frame(height: 5)
      if let level {
        Text(level, format: .percent.precision(.fractionLength(0)))
          .font(.system(size: 12, weight: .semibold).monospacedDigit())
          .frame(width: 37, alignment: .trailing)
      } else {
        Image(systemName: "lock.fill").frame(width: 37)
      }
    }
    .padding(.horizontal, 16)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.regularMaterial, in: Capsule())
    .overlay(Capsule().strokeBorder(.primary.opacity(0.18), lineWidth: 1))
  }
}
