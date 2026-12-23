import 'package:material_ui/material_ui.dart';

/// Quickstart: how to add the Face SDK, a first detection, liveness and comparison, the options and
/// the usual problems. The same steps as the other Face SDK demos, with the Dart calls.
class QuickstartScreen extends StatelessWidget {
  const QuickstartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Scaffold(
      appBar: AppBar(title: const Text('Quickstart')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Text(
            'Detect, check and compare faces on the device, in a photo or a camera frame.',
            style: theme.textTheme.bodyMedium?.copyWith(color: muted, height: 1.4),
          ),
          const SizedBox(height: 16),
          _Step(
            number: 1,
            title: 'Add the SDK',
            parts: [
              _Text('This app uses the qsvface_pro plugin, a path dependency in pubspec.yaml. The plugin '
                  'includes the Android AAR and the iOS XCFramework, and the models are inside them.'),
              _Text("The SDK checks the license when the engine is created, for this app's application "
                  'ID or bundle identifier.'),
            ],
          ),
          _Step(
            number: 2,
            title: 'Create the engine',
            parts: [
              _Text('Create one QsvFace, reuse it, and let every screen share it.'),
              _Code(r'''
import 'package:qsvface_pro/qsvface_pro.dart';

final qsv = await QsvFace.create(license);   // checks the license, loads the models
final image = await FaceImage.fromFile(path); // a photo, scaled down for analysis
'''),
            ],
          ),
          _Step(
            number: 3,
            title: 'Detect and check a face',
            parts: [
              _Text('detect returns the faces, largest first. An empty list means no face was found.'),
              _Code(r'''
final faces = await qsv.detect(image);
if (faces.isEmpty) return;
final face = faces.first;

final liveness = await qsv.checkLiveness(image, face);
final live = liveness.score >= 0.5;           // a live face scores high
final sharpness = face.sharpness;             // 0..100, higher is sharper
'''),
            ],
          ),
          _Step(
            number: 4,
            title: 'Extract a template and compare',
            parts: [
              _Text("A template is the face's features. Compare two templates for a 1:1 verification."),
              _Code(r'''
final template = await qsv.extractTemplate(image, face);
final score = FaceTemplate.verify(enrolled, template);   // same person when score >= 0.80
'''),
            ],
          ),
          _Step(
            number: 5,
            title: 'Camera frames',
            parts: [
              _Text('A live camera gives frames in the platform format: yuv420 on Android and bgra8888 '
                  'on iOS. Pass the planes and the sensor rotation to fromCameraFrame. The Face Demo '
                  'live screens do this in camera_frames.dart.'),
              _Code(r'''
final image = await FaceImage.fromCameraFrame(
  format: 'yuv420',                  // 'bgra8888' on iOS
  width: frame.width,
  height: frame.height,
  planes: [for (final p in frame.planes) CameraPlane(p.bytes, p.bytesPerRow, p.bytesPerPixel)],
  rotation: sensorOrientation,
  mirror: isFrontCamera,
);
'''),
            ],
          ),
          _Step(
            number: 6,
            title: 'Store a template',
            parts: [
              _Text('Save a template as bytes and read it back later. Templates never leave the device.'),
              _Code(r'''
final saved = template.bytes;                   // Uint8List
final restored = FaceTemplate.fromBytes(saved);
'''),
            ],
          ),
          _Step(
            number: 7,
            title: 'Face attributes (Face SDK Pro)',
            parts: [
              _Text('Face attributes give head pose, estimated age, gender, mask, glasses, eye state and '
                  'expression. They come with the same analysis, on the detected face.'),
              _Code(r'''
final attributes = await qsv.analyzeAttributes(image, face);
final yaw = attributes.yaw;                   // head pose, degrees
final age = attributes.ageYears.round();
'''),
            ],
          ),
          _Step(
            number: 8,
            title: 'Thresholds',
            parts: [
              _Bullets([
                'Liveness (0.5): a live face scores at least this. Lower it only with care.',
                'Match (0.80): two templates of the same person score at least this.',
                'Sharpness (0..100): higher is sharper. Blurred photos match less reliably.',
              ]),
            ],
          ),
          _Step(
            number: 9,
            title: 'Troubleshooting',
            parts: [
              _Bullets([
                'License error (FaceException): the license is missing, is for another application ID or '
                    'bundle identifier, or has expired. The code says which: licenseInvalid, '
                    'licenseAppMismatch or licenseExpired.',
                'Missing models or native library: check that the plugin is in pubspec.yaml and that '
                    'flutter pub get has run.',
                'No face found: use a photo where the face is larger and well lit.',
                'Low liveness: the face may be a photo or a screen, or the light is poor.',
                "The emulator's camera is a virtual scene; use a device for real faces.",
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.parts});

  final int number;
  final String title;
  final List<Widget> parts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: theme.colorScheme.onPrimary,
                child: Text('$number', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(title,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 8),
            ...parts,
          ],
        ),
      ),
    );
  }
}

class _Text extends StatelessWidget {
  const _Text(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text(text, style: const TextStyle(height: 1.4)),
      );
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.items);

  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final item in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text('•  $item', style: const TextStyle(height: 1.4)),
            ),
        ],
      );
}

class _Code extends StatelessWidget {
  const _Code(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          code.trim(),
          style: TextStyle(fontFamily: 'monospace', fontSize: 13, height: 1.4, color: scheme.onSurface),
        ),
      ),
    );
  }
}
