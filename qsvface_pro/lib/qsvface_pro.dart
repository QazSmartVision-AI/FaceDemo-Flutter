/// Face SDK Pro for Flutter: face detection, face sharpness, passive liveness, face templates for
/// 1:1 and 1:N matching and, with Face SDK Pro, face attributes. Everything runs on the device.
///
/// ```dart
/// final qsv = await QsvFace.create(license);
/// final image = await FaceImage.fromFile(path);
/// final faces = await qsv.detect(image);              // largest face first
/// final liveness = await qsv.checkLiveness(image, faces[0]);
/// final template = await qsv.extractTemplate(image, faces[0]);
/// final score = FaceTemplate.verify(template, enrolled);
/// await image.dispose();
/// ```
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart';

const MethodChannel _channel = MethodChannel('ai.qazsmartvision.qsvface');

/// Why an SDK call failed.
enum FaceErrorCode {
  /// The license is missing or malformed, is for another platform, or doesn't cover this
  /// SDK edition.
  licenseInvalid,

  /// The license doesn't cover this app's application ID or bundle identifier.
  licenseAppMismatch,

  /// The license has expired.
  licenseExpired,

  /// A model could not be loaded.
  modelUnavailable,

  /// The image could not be read, or the face is not inside it.
  invalidImage,

  /// The SDK could not analyze the face.
  inferenceFailed,

  /// The template is damaged or was made by another recognition model.
  invalidTemplate,

  /// The [QsvFace] or [FaceImage] was already closed.
  closed,

  /// This SDK edition doesn't support the call (face attributes need Face SDK Pro).
  unsupported,

  /// Any other platform error.
  unknown,
}

/// An error from the Face SDK.
class FaceException implements Exception {
  FaceException(this.code, this.message);

  final FaceErrorCode code;
  final String message;

  static FaceException _from(PlatformException error) => FaceException(
        FaceErrorCode.values.firstWhere((code) => code.name == error.code,
            orElse: () => FaceErrorCode.unknown),
        error.message ?? error.code,
      );

  @override
  String toString() => 'FaceException(${code.name}): $message';
}

Future<T> _invoke<T>(String method, [Map<String, Object?>? arguments]) async {
  try {
    return (await _channel.invokeMethod<T>(method, arguments)) as T;
  } on PlatformException catch (error) {
    throw FaceException._from(error);
  }
}

/// The SDK edition the app is built with.
enum FaceSdkEdition {
  /// Face SDK: detection, sharpness, liveness and face templates.
  basic,

  /// Face SDK Pro: adds face attributes.
  pro,
}

/// The Face SDK. Create one instance and reuse it: creating it checks the license and loads
/// the models, which takes a few hundred milliseconds. All calls run on a background thread.
class QsvFace {
  QsvFace._(this._handle, this.edition);

  final int _handle;

  /// The edition this instance runs.
  final FaceSdkEdition edition;
  bool _closed = false;

  /// Checks the license and loads the models. Throws [FaceException] if the license can't be
  /// used.
  static Future<QsvFace> create(String license) async {
    final result = await _invoke<Map>('create', {'license': license});
    return QsvFace._(result['handle'] as int, _edition(result['edition'] as String));
  }

  /// The edition linked into this build of the app.
  static Future<FaceSdkEdition> linkedEdition() async =>
      _edition(await _invoke<String>('edition'));

  /// This app's application ID (Android) or bundle identifier (iOS): what a license covers.
  static Future<String> applicationId() => _invoke<String>('applicationId');

  static FaceSdkEdition _edition(String name) =>
      name == 'pro' ? FaceSdkEdition.pro : FaceSdkEdition.basic;

  /// Finds the faces in the image, largest first.
  Future<List<Face>> detect(FaceImage image) async {
    final list = await _invoke<List>('detect', _args(image));
    final faces = <Face>[];
    for (var i = 0; i < list.length; i++) {
      final f = (list[i] as Map).cast<String, Object?>();
      faces.add(Face._(
        image,
        i,
        Rect.fromLTRB(_d(f['left']), _d(f['top']), _d(f['right']), _d(f['bottom'])),
        _d(f['confidence']),
        _d(f['sharpness']),
      ));
    }
    return faces;
  }

  /// Scores whether the face is a live person (0 to 1). Your app chooses the threshold.
  Future<LivenessResult> checkLiveness(FaceImage image, Face face) async =>
      LivenessResult._(_d(await _invoke<double>('checkLiveness', _args(image, face))));

  /// Computes the face template that [FaceTemplate.verify] compares.
  Future<FaceTemplate> extractTemplate(FaceImage image, Face face) async =>
      FaceTemplate.fromBytes(await _invoke<Uint8List>('extractTemplate', _args(image, face)));

  /// Face SDK Pro only: head pose, age, gender, mask, glasses, eye state and expression.
  /// Throws [FaceException] with [FaceErrorCode.unsupported] in Face SDK.
  Future<FaceAttributes> analyzeAttributes(FaceImage image, Face face) async =>
      FaceAttributes._((await _invoke<Map>('analyzeAttributes', _args(image, face)))
          .cast<String, Object?>());

  /// Releases the models. The instance can't be used afterwards.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    await _invoke<void>('close', {'handle': _handle});
  }

  Map<String, Object?> _args(FaceImage image, [Face? face]) {
    if (_closed) throw FaceException(FaceErrorCode.closed, 'This QsvFace was closed.');
    image._check();
    if (face != null && !identical(face._image, image)) {
      throw FaceException(FaceErrorCode.invalidImage, 'The face was detected in another image.');
    }
    return {'handle': _handle, 'image': image._id, if (face != null) 'face': face._index};
  }
}

double _d(Object? value) => (value as num).toDouble();

/// An image prepared for the SDK. It lives on the native side, so call [dispose] when done.
class FaceImage {
  FaceImage._(this._id, this.width, this.height);

  final int _id;

  /// Width and height in pixels, upright.
  final int width;
  final int height;
  bool _disposed = false;

  static FaceImage _from(Map result) =>
      FaceImage._(result['id'] as int, result['width'] as int, result['height'] as int);

  /// Decodes an image file, applies its EXIF orientation and scales it down so its longest
  /// edge is at most [maxEdge].
  static Future<FaceImage> fromFile(String path, {int maxEdge = 1600}) async =>
      _from(await _invoke<Map>('imageFromFile', {'path': path, 'maxEdge': maxEdge}));

  /// Decodes encoded image bytes (JPEG, PNG, HEIC…), like [fromFile].
  static Future<FaceImage> fromBytes(Uint8List bytes, {int maxEdge = 1600}) async =>
      _from(await _invoke<Map>('imageFromBytes', {'bytes': bytes, 'maxEdge': maxEdge}));

  /// Wraps a camera frame. [format] is `yuv420` (Android) or `bgra8888` (iOS); [planes] are
  /// the frame's planes as delivered by the camera.
  ///
  /// The SDK expects an upright, unmirrored image: [mirror] flips the frame left-right (for
  /// cameras that deliver front-camera frames mirrored), then [rotation] (0, 90, 180 or 270,
  /// clockwise) turns it upright.
  static Future<FaceImage> fromCameraFrame({
    required String format,
    required int width,
    required int height,
    required List<CameraPlane> planes,
    int rotation = 0,
    bool mirror = false,
  }) async =>
      _from(await _invoke<Map>('imageFromFrame', {
        'format': format,
        'width': width,
        'height': height,
        'planes': [
          for (final p in planes)
            {'bytes': p.bytes, 'rowStride': p.bytesPerRow, 'pixelStride': p.bytesPerPixel ?? 1},
        ],
        'rotation': rotation,
        'mirror': mirror,
      }));

  /// Crops [region] (clamped to the image), scales it to [size] x [size] pixels and returns
  /// it as JPEG. [mirror] flips the crop left-right, as a front camera preview shows it.
  Future<Uint8List> cropJpeg(Rect region, {int size = 320, bool mirror = false, int quality = 90}) {
    _check();
    return _invoke<Uint8List>('imageCrop', {
      'image': _id,
      'left': region.left,
      'top': region.top,
      'right': region.right,
      'bottom': region.bottom,
      'size': size,
      'mirror': mirror,
      'quality': quality,
    });
  }

  /// The whole image as JPEG, scaled so its longest edge is at most [maxEdge].
  Future<Uint8List> toJpeg({int maxEdge = 1600, bool mirror = false, int quality = 90}) {
    _check();
    return _invoke<Uint8List>(
        'imageJpeg', {'image': _id, 'maxEdge': maxEdge, 'mirror': mirror, 'quality': quality});
  }

  /// Releases the native image. Faces detected in it can't be used afterwards.
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _invoke<void>('imageDispose', {'image': _id});
  }

  void _check() {
    if (_disposed) throw FaceException(FaceErrorCode.closed, 'This FaceImage was disposed.');
  }
}

/// One camera plane, as the `camera` package's `Plane` provides it.
class CameraPlane {
  const CameraPlane(this.bytes, this.bytesPerRow, [this.bytesPerPixel]);

  final Uint8List bytes;
  final int bytesPerRow;
  final int? bytesPerPixel;
}

/// A face found by [QsvFace.detect]. Use it only with the image it was found in.
class Face {
  Face._(this._image, this._index, this.bounds, this.confidence, this.sharpness);

  final FaceImage _image;
  final int _index;

  /// The face box in image pixels.
  final Rect bounds;

  /// Detector confidence, 0 to 1.
  final double confidence;

  /// Face sharpness (OFIQ), 0 to 100, higher is sharper. It measures blur only.
  final double sharpness;
}

/// The result of [QsvFace.checkLiveness].
class LivenessResult {
  LivenessResult._(this.score);

  /// 0 to 1, higher is more likely a live person.
  final double score;
}

/// A face template: compare two with [verify]. Store it with [bytes] and load it with
/// [fromBytes]. The format is the same on Android and iOS.
class FaceTemplate {
  FaceTemplate._(this.bytes, this._values);

  static const int _size = 512;
  static const String _modelId = 'qsv-recognize-512-v1';

  /// The serialized template.
  final Uint8List bytes;
  final Float64List _values;

  /// Loads a serialized template. Throws [FaceException] with
  /// [FaceErrorCode.invalidTemplate] if it is damaged or from another recognition model.
  factory FaceTemplate.fromBytes(Uint8List bytes) {
    FaceException invalid() => FaceException(FaceErrorCode.invalidTemplate,
        'The template is damaged or was made by another recognition model.');
    final data = ByteData.sublistView(bytes);
    // "QSVT", version 1, model ID, value count, values (little-endian).
    if (bytes.length < 14 ||
        data.getUint32(0, Endian.little) != 0x51535654 ||
        data.getUint32(4, Endian.little) != 1) {
      throw invalid();
    }
    final idLength = data.getUint16(8, Endian.little);
    final offset = 10 + idLength + 4;
    if (bytes.length != offset + 4 * _size ||
        String.fromCharCodes(bytes, 10, 10 + idLength) != _modelId ||
        data.getUint32(10 + idLength, Endian.little) != _size) {
      throw invalid();
    }
    final values = Float64List(_size);
    for (var i = 0; i < _size; i++) {
      final v = data.getFloat32(offset + 4 * i, Endian.little);
      if (!v.isFinite) throw invalid();
      values[i] = v;
    }
    return FaceTemplate._(Uint8List.fromList(bytes), values);
  }

  /// Similarity of two templates, 0 to 1. Your app chooses the match threshold.
  static double verify(FaceTemplate a, FaceTemplate b) {
    var dot = 0.0;
    for (var i = 0; i < _size; i++) {
      dot += a._values[i] * b._values[i];
    }
    return 0.5 * math.max(-1.0, math.min(1.0, dot)) + 0.5;
  }
}

/// Gender estimated by [QsvFace.analyzeAttributes].
enum Gender { female, male }

/// Facial expression estimated by [QsvFace.analyzeAttributes].
enum Emotion { angry, disgusted, scared, happy, neutral, sad, surprised }

/// Face attributes from [QsvFace.analyzeAttributes] (Face SDK Pro).
class FaceAttributes {
  FaceAttributes._(Map<String, Object?> m)
      : yaw = _d(m['yaw']),
        pitch = _d(m['pitch']),
        roll = _d(m['roll']),
        ageYears = _d(m['ageYears']),
        femaleScore = _d(m['femaleScore']),
        maskScore = _d(m['maskScore']),
        glassesScore = _d(m['glassesScore']),
        imageLeftEyeClosureScore = _d(m['imageLeftEyeClosureScore']),
        imageRightEyeClosureScore = _d(m['imageRightEyeClosureScore']),
        _emotionScores = [for (final s in m['emotionScores'] as List) _d(s)];

  static const double _presence = 0.5;
  static const double _eyeClosure = 0.05;

  /// Head pose in degrees. [yaw] is positive when the face turns toward the image's right,
  /// [pitch] when looking up, [roll] when tilted counterclockwise in the image.
  final double yaw;
  final double pitch;
  final double roll;

  /// Estimated age in years.
  final double ageYears;
  final double femaleScore;
  final double maskScore;
  final double glassesScore;

  /// Eye closure scores. Left and right refer to the image, not the person.
  final double imageLeftEyeClosureScore;
  final double imageRightEyeClosureScore;
  final List<double> _emotionScores;

  Gender get gender => femaleScore >= _presence ? Gender.female : Gender.male;
  bool get hasMask => maskScore >= _presence;
  bool get hasGlasses => glassesScore >= _presence;
  bool get isImageLeftEyeOpen => imageLeftEyeClosureScore < _eyeClosure;
  bool get isImageRightEyeOpen => imageRightEyeClosureScore < _eyeClosure;

  /// The score for one expression.
  double emotionScore(Emotion emotion) => _emotionScores[emotion.index];

  /// The most likely expression.
  Emotion get emotion {
    var best = 0;
    for (var i = 1; i < _emotionScores.length; i++) {
      if (_emotionScores[i] > _emotionScores[best]) best = i;
    }
    return Emotion.values[best];
  }
}
