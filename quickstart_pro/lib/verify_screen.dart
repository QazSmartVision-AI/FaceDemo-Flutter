import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'face_sdk.dart';

import 'face_photo.dart';
import 'photo_analysis.dart';
import 'sdk.dart';
import 'ui.dart';

/// 1:1 verification: are the people in two photos the same person?
///
/// For each photo the app runs detect(), checkLiveness() and extractTemplate()
/// ([PhotoAnalysis]), then compares the two templates with [FaceTemplate.verify].
class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

/// One of the two photos being compared.
class _Slot {
  PhotoAnalysis? analysis;
  String status = '';
  int generation = 0;
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _slots = [_Slot(), _Slot()];

  Future<void> _pick(int index, ImageSource source) async {
    final path = await Ui.pickPhoto(source);
    if (path == null || !mounted) return;
    final slot = _slots[index];
    final generation = ++slot.generation;
    setState(() {
      slot.analysis = null;
      slot.status = 'Analyzing…';
    });
    String status;
    PhotoAnalysis? analysis;
    try {
      analysis = await PhotoAnalysis.run(path);
      status = analysis.log;
      final liveness = analysis.liveness;
      if (liveness != null) {
        status += analysis.isLive
            ? '\nLiveness: LIVE (${liveness.score.toStringAsFixed(2)} ≥ ${Sdk.livenessThreshold})'
            : '\nLiveness: SPOOF (${liveness.score.toStringAsFixed(2)} < ${Sdk.livenessThreshold})';
      }
    } on FaceException catch (error) {
      status = 'FaceException ${error.code.name}: ${error.message}';
    }
    if (!mounted || generation != slot.generation) return;
    setState(() {
      slot.analysis = analysis;
      slot.status = status;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('1:1 Verification')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 16),
            child: Text('Choose a photo for each side. The app detects the face, checks '
                'liveness, extracts a template, and compares the two templates.'),
          ),
          for (var i = 0; i < 2; i++) _slotCard(i),
          _verdictCard(),
        ]),
      );

  Widget _slotCard(int index) {
    final slot = _slots[index];
    final analysis = slot.analysis;
    return Section(title: 'Photo ${index + 1}', children: [
      if (analysis != null) ...[
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 260),
            child: FacePhoto(jpeg: analysis.preview, width: analysis.width,
                height: analysis.height, faces: analysis.faces),
          ),
        ),
        const SizedBox(height: 12),
      ],
      Text(slot.status.isEmpty ? 'Choose photo ${index + 1}.' : slot.status, style: Ui.mono),
      const SizedBox(height: 12),
      SourceButtons(onPick: (source) => _pick(index, source)),
    ]);
  }

  /// Compares the two templates once both photos are analyzed.
  Widget _verdictCard() {
    final first = _slots[0].analysis?.template;
    final second = _slots[1].analysis?.template;
    if (first == null || second == null) {
      return const Section(title: '1:1 VERIFICATION', children: [
        Text('Waiting for two faces',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.grey)),
        SizedBox(height: 8),
        Text('Both photos need exactly one face. Then FaceTemplate.verify(template1, '
            'template2) compares them.'),
      ]);
    }
    final score = FaceTemplate.verify(first, second);
    final same = score >= Sdk.matchThreshold;
    final spoof = !_slots[0].analysis!.isLive || !_slots[1].analysis!.isLive;
    return Section(title: '1:1 VERIFICATION', children: [
      Text(same ? 'Same person' : 'Different people',
          style: TextStyle(
              fontSize: 22, fontWeight: FontWeight.w600, color: same ? Ui.live : Ui.spoof)),
      const SizedBox(height: 8),
      Text(
          'FaceTemplate.verify(template1, template2) → ${score.toStringAsFixed(2)}\n'
          '${score.toStringAsFixed(2)} ${same ? '≥' : '<'} threshold '
          '${Sdk.matchThreshold.toStringAsFixed(2)} (set by the app)'
          '${spoof ? '\nNote: at least one photo failed the liveness check.' : ''}',
          style: Ui.mono),
    ]);
  }
}
