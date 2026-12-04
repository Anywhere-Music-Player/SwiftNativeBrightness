enum KeyboardStep {
  static func nextPercent(from level: Float, up: Bool) -> Float {
    let percent = (level * 100).rounded() + (up ? 1 : -1)
    return min(100, max(0, percent)) / 100
  }
}
