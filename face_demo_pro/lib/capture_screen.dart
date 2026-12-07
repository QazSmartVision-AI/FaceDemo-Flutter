import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';

import 'camera_frames.dart';
import 'camera_view.dart';
import 'photo_input.dart';
import 'services.dart';
import 'ui.dart';

/// Takes a photo for enrollment: the live preview with face boxes and a hint, then the shutter
/// keeps the next frame. Returns a [PhotoInput].
class CaptureScreen extends StatefulWidget {
  const CaptureScreen({super.key});

  @override
  State<CaptureScreen> createState() => _CaptureScreenState();
}

class _CaptureScreenState extends State<CaptureScreen> with WidgetsBindingObserver {
  late final FaceCamera _camera = FaceCamera(_onFrame);
  String? _error;
  String _hint = 'Look at the camera';
  List<FaceBox> _boxes = [];
  int _imageWidth = 0, _imageHeight = 0;
  bool _capture = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _open();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera.close();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _camera.close();
    } else if (state == AppLifecycleState.resumed && _camera.controller == null && !_done) {
      _open();
    }
  }

  Future<void> _open() async {
    final error = await _camera.open();
    if (mounted) setState(() => _error = error);
  }

  Future<void> _onFrame(CameraImage frame, CameraDescription camera) async {
    if (_done) return;
    final mirrored = camera.lensDirection == CameraLensDirection.front;
    final FaceImage image;
    try {
      image = await CameraFrames.toFaceImage(frame, camera);
    } on FaceException {
      return;
    }
    if (_capture) {
      // Keep this frame (the caller disposes it).
      _done = true;
      if (mounted) Navigator.pop(context, PhotoInput.camera(image, mirrored: mirrored));
      return;
    }
    try {
      final faces = await (await Services.sdk()).detect(image);
      if (!mounted) return;
      setState(() {
        _imageWidth = image.width;
        _imageHeight = image.height;
        _boxes = [for (final f in faces) FaceBox(f.bounds, AppColors.brandAccent)];
        _hint = faces.isEmpty
            ? 'Look at the camera'
            : faces.length == 1
                ? 'Hold still and tap the shutter'
                : 'Only one face, please';
      });
    } on FaceException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      await image.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _camera.controller;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        if (controller != null)
          CameraPreviewBox(
            controller: controller,
            overlay: FaceBoxPainter(_boxes, _imageWidth, _imageHeight, _camera.front),
          ),
        if (_error != null)
          Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
            ),
          ),
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                GlassButton(icon: Icons.close, tooltip: 'Close', onPressed: () => Navigator.pop(context)),
                const Spacer(),
                GlassButton(
                  icon: Icons.cameraswitch_outlined,
                  tooltip: 'Switch camera',
                  onPressed: () {
                    _camera.front = !_camera.front;
                    setState(() => _boxes = []);
                    _open();
                  },
                ),
              ]),
            ),
            const SizedBox(height: 8),
            if (_error == null) CameraHint(_capture ? 'Capturing…' : _hint),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Semantics(
                label: 'Take photo',
                button: true,
                child: GestureDetector(
                  onTap: controller == null || _capture ? null : () => setState(() => _capture = true),
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 5),
                    ),
                    padding: const EdgeInsets.all(5),
                    child: const DecoratedBox(
                        decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}
