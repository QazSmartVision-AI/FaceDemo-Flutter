import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'face_sdk.dart';

import 'face_photo.dart';
import 'photo_analysis.dart';
import 'sdk.dart';
import 'ui.dart';

/// 1:N identification: who, among the enrolled people, is in this photo?
///
/// The SDK provides 1:1 verification; 1:N is built on it. Enrolling keeps the face template
/// from [PhotoAnalysis]. Identifying compares the new template with every enrolled one using
/// [FaceTemplate.verify] and picks the highest score (see [_identify]). In a real app, save
/// templates with [FaceTemplate.bytes] and load them with [FaceTemplate.fromBytes]; here they
/// are kept in memory.
class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({super.key});

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _Person {
  _Person(this.name, this.template, this.face);

  final String name;
  final FaceTemplate template;
  final Uint8List? face;
}

class _Match {
  _Match(this.person, this.score);

  final _Person person;
  final double score;
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  static const _topResults = 3;

  final _enrolled = <_Person>[];
  String _enrollStatus = '';
  String _identifyStatus = '';
  PhotoAnalysis? _probe;

  Future<PhotoAnalysis?> _analyze(ImageSource source, void Function(String) setStatus) async {
    final path = await Ui.pickPhoto(source);
    if (path == null || !mounted) return null;
    setState(() => setStatus('Analyzing…'));
    try {
      final analysis = await PhotoAnalysis.run(path);
      var text = analysis.log;
      final liveness = analysis.liveness;
      if (liveness != null) {
        text += analysis.isLive
            ? '\nLiveness: LIVE (${liveness.score.toStringAsFixed(2)} ≥ ${Sdk.livenessThreshold})'
            : '\nLiveness: SPOOF (${liveness.score.toStringAsFixed(2)} < ${Sdk.livenessThreshold})';
      }
      if (mounted) setState(() => setStatus(text));
      return analysis;
    } on FaceException catch (error) {
      if (mounted) {
        setState(() => setStatus('FaceException ${error.code.name}: ${error.message}'));
      }
      return null;
    }
  }

  /// Enrolling = keeping the template (and a name) for later searches.
  Future<void> _enroll(ImageSource source) async {
    final analysis = await _analyze(source, (s) => _enrollStatus = s);
    final template = analysis?.template;
    if (template == null || !mounted) return;
    setState(() {
      final person = _Person('Person ${_enrolled.length + 1}', template, analysis!.faceCrop);
      _enrolled.add(person);
      _enrollStatus += '\n→ enrolled as ${person.name}';
    });
  }

  Future<void> _identifyPhoto(ImageSource source) async {
    final analysis = await _analyze(source, (s) => _identifyStatus = s);
    if (analysis != null && mounted) setState(() => _probe = analysis);
  }

  /// 1:N identification: FaceTemplate.verify(probe, each enrolled template), highest score
  /// first. This is the whole search.
  List<_Match> _identify(FaceTemplate probe) =>
      _enrolled.map((p) => _Match(p, FaceTemplate.verify(probe, p.template))).toList()
        ..sort((a, b) => b.score.compareTo(a.score));

  @override
  Widget build(BuildContext context) {
    final count = _enrolled.length;
    return Scaffold(
      appBar: AppBar(title: const Text('1:N Identification')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 16),
          child: Text("1:N is built on 1:1: the new face's template is compared with every "
              'enrolled template using FaceTemplate.verify, and the highest score wins.'),
        ),
        Section(title: '1. Enroll faces', children: [
          Text('$count ${count == 1 ? 'person' : 'people'} enrolled',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          if (_enrolled.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 86,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final p in _enrolled)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Column(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: p.face == null
                            ? const SizedBox(width: 64, height: 64)
                            : Image.memory(p.face!, width: 64, height: 64),
                      ),
                      const SizedBox(height: 4),
                      Text(p.name, style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 8),
          Text(
              _enrollStatus.isEmpty
                  ? 'Add photos with one face each. Their templates are kept for the search.'
                  : _enrollStatus,
              style: Ui.mono),
          const SizedBox(height: 12),
          SourceButtons(onPick: _enroll),
        ]),
        Section(title: '2. Identify a photo', children: [
          if (_probe != null) ...[
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: FacePhoto(jpeg: _probe!.preview, width: _probe!.width,
                    height: _probe!.height, faces: _probe!.faces),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Text(_identifyStatus.isEmpty ? 'Choose a photo to identify.' : _identifyStatus,
              style: Ui.mono),
          const SizedBox(height: 12),
          SourceButtons(onPick: _identifyPhoto),
        ]),
        _verdict(),
      ]),
    );
  }

  Widget _verdict() {
    const grey = TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.grey);
    final probe = _probe;
    if (probe == null) {
      return const Section(
          title: '1:N IDENTIFICATION', children: [Text('Waiting for a photo', style: grey)]);
    }
    final template = probe.template;
    if (template == null) {
      return const Section(
          title: '1:N IDENTIFICATION', children: [Text('No single face to identify', style: grey)]);
    }
    if (_enrolled.isEmpty) {
      return const Section(title: '1:N IDENTIFICATION', children: [
        Text('No one enrolled yet', style: grey),
        SizedBox(height: 8),
        Text('Enroll at least one face in step 1.'),
      ]);
    }
    final matches = _identify(template);
    final best = matches.first;
    final known = best.score >= Sdk.matchThreshold;
    final detail = StringBuffer();
    for (final m in matches.take(_topResults)) {
      detail.writeln('verify(probe, ${m.person.name}) → ${m.score.toStringAsFixed(2)}');
    }
    if (matches.length > _topResults) {
      detail.writeln('… and ${matches.length - _topResults} more');
    }
    detail.write('best ${best.score.toStringAsFixed(2)} ${known ? '≥' : '<'} threshold '
        '${Sdk.matchThreshold.toStringAsFixed(2)} (set by the app)\n'
        '${matches.length} templates compared');
    return Section(title: '1:N IDENTIFICATION', children: [
      Text(known ? best.person.name : 'Unknown person',
          style: TextStyle(
              fontSize: 22, fontWeight: FontWeight.w600, color: known ? Ui.live : Ui.spoof)),
      const SizedBox(height: 8),
      Text(detail.toString(), style: Ui.mono),
    ]);
  }
}
