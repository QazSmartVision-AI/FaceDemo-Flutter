import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';

/// Shared colors, text styles and widgets.
class Ui {
  static const live = Color(0xFF1B7F3B);
  static const spoof = Color(0xFFBA1A1A);
  static const mono = TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 1.4);

  static final _picker = ImagePicker();

  /// Lets the user pick a photo from the gallery or take one. Returns its path, or null.
  static Future<String?> pickPhoto(ImageSource source) async {
    final file = await _picker.pickImage(
        source: source, preferredCameraDevice: CameraDevice.front, requestFullMetadata: false);
    return file?.path;
  }
}

/// Monospace text on a tinted background.
class CodeBlock extends StatelessWidget {
  const CodeBlock(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(text, style: Ui.mono),
      );
}

/// "Gallery" and "Camera" buttons.
class SourceButtons extends StatelessWidget {
  const SourceButtons({super.key, required this.onPick});

  final void Function(ImageSource source) onPick;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onPick(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Gallery'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: OutlinedButton.icon(
            onPressed: () => onPick(ImageSource.camera),
            icon: const Icon(Icons.photo_camera_outlined),
            label: const Text('Camera'),
          ),
        ),
      ]);
}

/// A titled section card.
class Section extends StatelessWidget {
  const Section({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(bottom: 16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            ...children,
          ]),
        ),
      );
}

/// Formats an SDK or file error for the status text.
String describeError(Object error) => error.toString();
