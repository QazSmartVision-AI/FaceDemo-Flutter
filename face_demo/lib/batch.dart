import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'face_analysis.dart';
import 'face_sdk.dart';
import 'names.dart';
import 'services.dart';
import 'ui.dart';

/// The result for one face in a photo with several faces (enroll).
class EnrollOutcome {
  const EnrollOutcome({
    required this.crop,
    required this.name,
    required this.added,
    required this.photoCount,
    this.score,
  });

  final Uint8List crop;
  final String name;

  /// True when the face matched an enrolled person and was added to them; false for a new person.
  final bool added;

  /// The match score against that person, when the face was added to them.
  final double? score;
  final int photoCount;
}

/// Enrolls every face in a photo with more than one face, with no name prompt. A face that matches an
/// enrolled person (score at or above Config.matchThreshold) is added to that person; any other face
/// becomes a new person with a random name. Faces are handled in order.
Future<List<EnrollOutcome>> batchEnroll(FaceImage image, {required bool mirror}) async {
  final qsv = await Services.sdk();
  final store = await Services.store();
  final faces = await qsv.detect(image);
  final taken = store.people.map((p) => p.name).toList();
  final outcomes = <EnrollOutcome>[];
  for (final face in faces) {
    final template = await qsv.extractTemplate(image, face);
    final crop = await image.cropJpeg(faceSquare(face.bounds, image), mirror: mirror);
    final best = store.search(template, 1).firstOrNull;
    final existing = best != null && best.score >= Config.matchThreshold ? store.get(best.id) : null;
    if (existing != null) {
      final person = await store.enroll(existing.name, template, crop);
      outcomes.add(EnrollOutcome(
          crop: crop, name: person.name, added: true, score: best!.score, photoCount: person.photoCount));
    } else {
      final name = Names.random(taken);
      taken.add(name);
      final person = await store.enroll(name, template, crop);
      outcomes.add(EnrollOutcome(crop: crop, name: person.name, added: false, photoCount: person.photoCount));
    }
  }
  return outcomes;
}

/// The enroll result for a photo with several faces, with a Done button.
class BatchEnrollResults extends StatelessWidget {
  const BatchEnrollResults({super.key, required this.outcomes, required this.onDone});

  final List<EnrollOutcome> outcomes;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('${outcomes.length} faces found and enrolled',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 12),
      for (final outcome in outcomes)
        Card(
          margin: const EdgeInsets.only(bottom: 12),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              FaceThumb(image: MemoryImage(outcome.crop), size: 64),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(outcome.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    outcome.added && outcome.score != null
                        ? 'Added to this person · score ${outcome.score!.toStringAsFixed(2)} · '
                            '${outcome.photoCount} photos'
                        : 'New person enrolled',
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      const SizedBox(height: 4),
      FilledButton(
        onPressed: onDone,
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: const Text('Done'),
      ),
    ]);
  }
}
