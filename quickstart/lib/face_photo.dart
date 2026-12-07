import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';

/// A photo with its detected face boxes drawn on top.
class FacePhoto extends StatelessWidget {
  const FacePhoto({super.key, required this.jpeg, required this.width, required this.height,
      required this.faces});

  final Uint8List jpeg;

  /// Size of the analyzed image, which the face boxes refer to.
  final int width;
  final int height;
  final List<Face> faces;

  @override
  Widget build(BuildContext context) => AspectRatio(
        aspectRatio: width / height,
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(jpeg, fit: BoxFit.fill, gaplessPlayback: true),
          CustomPaint(painter: _BoxPainter(faces, width)),
        ]),
      );
}

class _BoxPainter extends CustomPainter {
  _BoxPainter(this.faces, this.imageWidth);

  final List<Face> faces;
  final int imageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / imageWidth;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0xFF2F74E0);
    for (final face in faces) {
      final b = face.bounds;
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(b.left * scale, b.top * scale, b.right * scale, b.bottom * scale),
              const Radius.circular(6)),
          paint);
    }
  }

  @override
  bool shouldRepaint(_BoxPainter old) => old.faces != faces || old.imageWidth != imageWidth;
}
