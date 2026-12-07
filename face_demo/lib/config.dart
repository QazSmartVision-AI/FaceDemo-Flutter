/// Decision thresholds and tuning. The SDK returns scores only; the app decides.
class Config {
  /// Live when LivenessResult.score >= this.
  static const livenessThreshold = 0.5;

  /// Same person when the FaceTemplate.verify score >= this.
  static const matchThreshold = 0.80;

  /// Number of candidates shown on the identify screen.
  static const topMatches = 3;

  /// Photos are scaled down to this longest edge before analysis.
  static const maxImageEdge = 1600;

  /// Live camera: weight of the newest liveness score in the running average.
  static const livenessSmoothing = 0.4;
}
