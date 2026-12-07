import 'dart:ui' show Rect;
import 'dart:typed_data';

import 'face_sdk.dart';

import 'sdk.dart';

/// The Face SDK steps for one photo, in order:
///
/// 1. [QsvFace.detect] finds the faces.
/// 2. [QsvFace.checkLiveness] scores whether the face is a live person.
/// 3. [QsvFace.extractTemplate] computes the face template used for comparison.
/// 4. Face SDK Pro only: [QsvFace.analyzeAttributes] estimates head pose and other attributes.
///
/// Two templates are then compared with [FaceTemplate.verify]. Each call is recorded in [log]
/// so the screen can show what the SDK returned.
class PhotoAnalysis {
  PhotoAnalysis._(this.faces, this.liveness, this.template, this.log, this.preview,
      this.width, this.height, this.faceCrop);

  /// Faces found by detect(), largest first.
  final List<Face> faces;

  /// Null unless exactly one face was found.
  final LivenessResult? liveness;
  final FaceTemplate? template;

  /// One line per SDK call: what was called and what it returned.
  final String log;

  /// The analyzed photo as JPEG, with its size in pixels, for drawing the face boxes.
  final Uint8List preview;
  final int width;
  final int height;

  /// A square crop of the face, when exactly one face was found.
  final Uint8List? faceCrop;

  bool get isLive => liveness != null && liveness!.score >= Sdk.livenessThreshold;

  /// Runs the SDK on the photo at [path].
  static Future<PhotoAnalysis> run(String path) async {
    final qsv = await Sdk.get();
    final photo = await FaceImage.fromFile(path, maxEdge: Sdk.maxImageEdge);
    try {
      final log = StringBuffer();
      final preview = await photo.toJpeg(maxEdge: 1024);

      // 1. Detect faces.
      final faces = await qsv.detect(photo);
      log.writeln('detect(photo) → ${faces.length == 1 ? '1 face' : '${faces.length} faces'}');

      // Liveness and the template need exactly one face, so the result is unambiguous.
      if (faces.length != 1) {
        log.write('→ needs exactly one face; skipped liveness and template');
        return PhotoAnalysis._(faces, null, null, log.toString(), preview, photo.width,
            photo.height, null);
      }
      final face = faces.first;
      log.writeln('face.sharpness → ${face.sharpness.toStringAsFixed(0)} (0–100)');

      // 2. Check liveness. The score is in [0, 1]; the app decides the threshold.
      final liveness = await qsv.checkLiveness(photo, face);
      log.writeln('checkLiveness(photo, face) → score ${liveness.score.toStringAsFixed(2)}');

      // 3. Extract the face template (what verify() compares).
      final template = await qsv.extractTemplate(photo, face);
      log.writeln('extractTemplate(photo, face) → template');

      // 4. Face SDK Pro only: face attributes.
      if (qsv.edition == FaceSdkEdition.pro) {
        log.writeln(_describe(await qsv.analyzeAttributes(photo, face)));
      }

      final crop = await photo.cropJpeg(_square(face.bounds, photo), size: 160);
      return PhotoAnalysis._(faces, liveness, template, log.toString().trim(), preview,
          photo.width, photo.height, crop);
    } finally {
      await photo.dispose();
    }
  }

  static String _describe(FaceAttributes a) {
    String signed(double v) => '${v >= 0 ? '+' : ''}${v.round()}°';
    String name(Enum e) => e.name[0].toUpperCase() + e.name.substring(1);
    return 'analyzeAttributes(photo, face) → yaw ${signed(a.yaw)}, pitch ${signed(a.pitch)}, '
        'roll ${signed(a.roll)}\n'
        'Estimated age ${a.ageYears.round()} · ${name(a.gender)}\n'
        '${a.hasMask ? 'Mask' : 'No mask'} · ${a.hasGlasses ? 'Glasses' : 'No eyewear'}\n'
        'Eyes: image-left ${a.isImageLeftEyeOpen ? 'open' : 'closed'} · '
        'image-right ${a.isImageRightEyeOpen ? 'open' : 'closed'}\n'
        'Expression: ${name(a.emotion)}';
  }
}

/// A square around the face with some margin, kept inside the image.
Rect _square(Rect face, FaceImage image) {
  final side = (face.width > face.height ? face.width : face.height) * 1.6;
  final edge = [side, image.width.toDouble(), image.height.toDouble()].reduce((a, b) => a < b ? a : b);
  final left = (face.center.dx - edge / 2).clamp(0.0, image.width - edge);
  final top = (face.center.dy - edge / 2).clamp(0.0, image.height - edge);
  return Rect.fromLTWH(left, top, edge, edge);
}
