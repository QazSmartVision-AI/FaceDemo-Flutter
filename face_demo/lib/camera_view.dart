import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'camera_frames.dart';

/// Opens a camera at 1280x720 and streams its frames. Only one frame is handled at a time;
/// frames that arrive meanwhile are dropped.
class FaceCamera {
  FaceCamera(this.onFrame);

  /// Handles one frame. Frames are dropped until the returned future completes.
  final Future<void> Function(CameraImage frame, CameraDescription camera) onFrame;

  CameraController? controller;
  CameraDescription? camera;
  bool front = true;
  bool _busy = false;
  int _generation = 0;

  /// Opens (or reopens) the camera. Returns an error message, or null.
  Future<String?> open() async {
    final generation = ++_generation;
    await close(keepGeneration: true);
    final description =
        await findCamera(front ? CameraLensDirection.front : CameraLensDirection.back);
    if (description == null) return 'The camera is not available.';
    front = description.lensDirection == CameraLensDirection.front;
    final next = CameraController(description, ResolutionPreset.high,
        enableAudio: false, imageFormatGroup: CameraFrames.format);
    try {
      await next.initialize();
      // Keep iOS frames portrait and upright whatever the device orientation.
      if (Platform.isIOS) await next.lockCaptureOrientation(DeviceOrientation.portraitUp);
      if (generation != _generation) {
        await next.dispose();
        return null;
      }
      camera = description;
      controller = next;
      await next.startImageStream((frame) {
        if (_busy || generation != _generation) return;
        _busy = true;
        onFrame(frame, description).whenComplete(() => _busy = false);
      });
      return null;
    } on CameraException catch (error) {
      await next.dispose();
      return error.code == 'CameraAccessDenied' || error.code.contains('Permission')
          ? 'Camera permission is needed.'
          : 'The camera is not available.';
    }
  }

  Future<void> close({bool keepGeneration = false}) async {
    if (!keepGeneration) _generation++;
    final old = controller;
    controller = null;
    if (old != null) {
      try {
        if (old.value.isStreamingImages) await old.stopImageStream();
      } on CameraException {
        // Already stopped.
      }
      await old.dispose();
    }
  }
}

/// The camera preview filling its space, with [overlay] drawn in upright image coordinates
/// on top. [imageSize] is the analyzed frame size (upright).
class CameraPreviewBox extends StatelessWidget {
  const CameraPreviewBox({super.key, required this.controller, this.overlay});

  final CameraController controller;
  final CustomPainter? overlay;

  @override
  Widget build(BuildContext context) {
    final size = controller.value.previewSize;
    if (!controller.value.isInitialized || size == null) return const ColoredBox(color: Colors.black);
    // previewSize is in sensor orientation (landscape); the app is portrait.
    final width = size.shortestSide;
    final height = size.longestSide;
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(fit: StackFit.expand, children: [
              CameraPreview(controller),
              if (overlay != null) CustomPaint(painter: overlay),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A face box with an optional label, in upright image coordinates.
class FaceBox {
  const FaceBox(this.rect, this.color, [this.label]);

  final Rect rect;
  final Color color;
  final String? label;
}

/// Draws face boxes, mirrored for the front camera so they line up with the preview.
class FaceBoxPainter extends CustomPainter {
  FaceBoxPainter(this.boxes, this.imageWidth, this.imageHeight, this.mirrored);

  final List<FaceBox> boxes;
  final int imageWidth;
  final int imageHeight;
  final bool mirrored;

  @override
  void paint(Canvas canvas, Size size) {
    if (imageWidth == 0) return;
    final sx = size.width / imageWidth;
    final sy = size.height / imageHeight;
    for (final box in boxes) {
      var r = Rect.fromLTRB(box.rect.left * sx, box.rect.top * sy, box.rect.right * sx, box.rect.bottom * sy);
      if (mirrored) r = Rect.fromLTRB(size.width - r.right, r.top, size.width - r.left, r.bottom);
      final stroke = size.width / 160;
      canvas.drawRRect(
          RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.08)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke
            ..color = box.color);
      final label = box.label;
      if (label == null) continue;
      final text = TextPainter(
        text: TextSpan(
            text: label,
            style: TextStyle(color: Colors.white, fontSize: size.width / 22, fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
      )..layout();
      final pad = size.width / 80;
      final tag = Rect.fromLTWH(r.left, r.top - text.height - pad * 2 - stroke, text.width + pad * 2,
          text.height + pad * 2);
      canvas.drawRRect(RRect.fromRectAndRadius(tag, Radius.circular(pad)), Paint()..color = box.color);
      text.paint(canvas, Offset(tag.left + pad, tag.top + pad));
    }
  }

  @override
  bool shouldRepaint(FaceBoxPainter old) => true;
}

/// A round translucent button for camera screens.
class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.black.withValues(alpha: 0.4),
        shape: const CircleBorder(),
        child: IconButton(
          tooltip: tooltip,
          icon: Icon(icon, color: Colors.white),
          onPressed: onPressed,
        ),
      );
}

/// A text hint on dark glass.
class CameraHint extends StatelessWidget {
  const CameraHint(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 15)),
      );
}
