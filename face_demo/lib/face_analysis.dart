import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'face_sdk.dart';

import 'config.dart';
import 'services.dart';

enum AnalysisStatus { ok, noFace, multipleFaces }

/// Detection, liveness, template and face attributes for one photo.
class FaceAnalysis {
  const FaceAnalysis._(this.status, this.faceCount,
      {this.faceCrop, this.liveness, this.sharpness, this.template, this.attributes});

  final AnalysisStatus status;
  final int faceCount;

  /// Square face crop (JPEG).
  final Uint8List? faceCrop;
  final double? liveness;

  /// Face sharpness (OFIQ, 0..100) from detection.
  final double? sharpness;
  final FaceTemplate? template;

  /// Face attributes (Face Demo Pro only).
  final FaceAttributes? attributes;

  bool get isLive => liveness != null && liveness! >= Config.livenessThreshold;

  /// The photo must contain exactly one face to be analyzed. [mirrorCrop] flips the face crop
  /// left-right (a front camera photo, shown like the preview).
  static Future<FaceAnalysis> run(QsvFace qsv, FaceImage image, {bool mirrorCrop = false}) async {
    final faces = await qsv.detect(image);
    if (faces.isEmpty) return const FaceAnalysis._(AnalysisStatus.noFace, 0);
    if (faces.length > 1) return FaceAnalysis._(AnalysisStatus.multipleFaces, faces.length);
    final face = faces.first;
    final liveness = await qsv.checkLiveness(image, face);
    final template = await qsv.extractTemplate(image, face);
    final attributes = Services.isPro ? await qsv.analyzeAttributes(image, face) : null;
    final crop = await image.cropJpeg(faceSquare(face.bounds, image), mirror: mirrorCrop);
    return FaceAnalysis._(AnalysisStatus.ok, 1,
        faceCrop: crop,
        liveness: liveness.score,
        sharpness: face.sharpness,
        template: template,
        attributes: attributes);
  }
}

/// A square around the face with margin, kept inside the image.
Rect faceSquare(Rect face, FaceImage image) {
  var side = (face.width > face.height ? face.width : face.height) * 1.6;
  if (side > image.width) side = image.width.toDouble();
  if (side > image.height) side = image.height.toDouble();
  final left = (face.center.dx - side / 2).clamp(0.0, image.width - side);
  final top = (face.center.dy - side / 2).clamp(0.0, image.height - side);
  return Rect.fromLTWH(left, top, side, side);
}
