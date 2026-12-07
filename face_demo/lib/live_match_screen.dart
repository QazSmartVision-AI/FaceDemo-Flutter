import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';

import 'config.dart';
import 'face_store.dart';
import 'ui.dart';

/// One live camera match.
class LiveMatch {
  const LiveMatch({
    required this.faceCrop,
    required this.person,
    required this.score,
    required this.liveness,
    required this.sharpness,
    required this.attributes,
    required this.mirrored,
  });

  final Uint8List faceCrop;
  final Person person;
  final double score;
  final double liveness;
  final double sharpness;
  final FaceAttributes? attributes;

  /// Front camera: the crop and the attributes are shown mirrored, like the preview.
  final bool mirrored;
}

/// The live camera's "Stop on match" result: the face captured from the camera beside the
/// enrolled photo. Pops true for "Done" (close the camera too), false for "Scan again".
class LiveMatchScreen extends StatelessWidget {
  const LiveMatchScreen({super.key, required this.match});

  final LiveMatch match;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget labeled(String label, Widget child) => Column(children: [
          child,
          const SizedBox(height: 6),
          Text(label, style: theme.textTheme.labelMedium),
        ]);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.pop(context, false);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Person identified')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            labeled('Camera', FaceThumb(image: MemoryImage(match.faceCrop))),
            labeled('Enrolled', FaceThumb(image: FileImage(match.person.thumbnail))),
          ]),
          const SizedBox(height: 16),
          Text(match.person.name,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall
                  ?.copyWith(color: AppColors.live, fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          Text(
              'Match score ${match.score.toStringAsFixed(2)} '
              '(threshold ${Config.matchThreshold.toStringAsFixed(2)})',
              textAlign: TextAlign.center,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          ScorePills(liveness: match.liveness, sharpness: match.sharpness),
          if (match.attributes != null) ...[
            const SizedBox(height: 16),
            AttributesCard(match.attributes!, mirrored: match.mirrored),
          ],
          const SizedBox(height: 24),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context, false),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('Scan again'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(context, true),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                child: const Text('Done'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
