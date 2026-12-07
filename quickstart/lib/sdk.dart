import 'face_sdk.dart';

import 'licenses.dart';

/// One QsvFace shared by the whole app. Creating it checks the license and loads the models,
/// which takes a few hundred milliseconds, so create it once and reuse it.
class Sdk {
  /// The SDK returns scores; the app decides. Live when LivenessResult.score >= this.
  static const livenessThreshold = 0.5;

  /// Same person when FaceTemplate.verify(a, b) >= this.
  static const matchThreshold = 0.80;

  /// Photos are scaled down to this longest edge before analysis.
  static const maxImageEdge = 1600;

  /// The Pro Quickstart links Face SDK Pro, which adds face attributes. Set by [init].
  static bool isPro = false;

  /// Reads which SDK edition this app links. Call once before runApp.
  static Future<void> init() async {
    isPro = await QsvFace.linkedEdition() == FaceSdkEdition.pro;
  }

  static Future<QsvFace>? _instance;

  /// Loads the models on first use, with this app's license. Throws FaceException if the
  /// license can't be used.
  static Future<QsvFace> get() => _instance ??= () async {
        return QsvFace.create(Licenses.forApp(await QsvFace.applicationId()));
      }()
          .catchError((Object error) {
        _instance = null; // try again next time
        throw error;
      });
}
