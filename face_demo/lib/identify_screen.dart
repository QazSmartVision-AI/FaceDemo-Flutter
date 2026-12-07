import 'package:material_ui/material_ui.dart';

import 'config.dart';
import 'face_analysis.dart';
import 'face_store.dart';
import 'photo_input.dart';
import 'services.dart';
import 'ui.dart';

/// Analyzes a photo and identifies its face against the enrolled people (1:N).
class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({super.key, required this.input});

  final PhotoInput input;

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _Candidate {
  const _Candidate(this.person, this.score);

  final Person person;
  final double score;
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  FaceAnalysis? _analysis;
  String? _error;
  List<_Candidate> _candidates = [];
  int _enrolled = 0;
  double _searchMillis = 0;

  @override
  void initState() {
    super.initState();
    _identify();
  }

  Future<void> _identify() async {
    try {
      final qsv = await Services.sdk();
      final image = await widget.input.open();
      final FaceAnalysis result;
      try {
        result = await FaceAnalysis.run(qsv, image, mirrorCrop: widget.input.mirrored);
      } finally {
        await image.dispose();
      }
      if (!mounted) return;
      if (result.status != AnalysisStatus.ok) {
        setState(() => _error = result.status == AnalysisStatus.noFace
            ? 'No face was found in this photo.'
            : '${result.faceCount} faces were found. Use a photo with exactly one face.');
        return;
      }
      final store = await Services.store();
      final watch = Stopwatch()..start();
      final matches = store.search(result.template!, Config.topMatches);
      _searchMillis = watch.elapsedMicroseconds / 1000;
      _candidates = [
        for (final m in matches)
          if (store.get(m.id) case final person?) _Candidate(person, m.score),
      ];
      _enrolled = store.size;
      setState(() => _analysis = result);
    } on Object catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;
    return Scaffold(
      appBar: AppBar(title: const Text('Identify face')),
      body: _error != null
          ? ErrorView(_error!)
          : analysis == null
              ? const Center(child: CircularProgressIndicator())
              : _content(analysis),
    );
  }

  Widget _content(FaceAnalysis analysis) {
    final theme = Theme.of(context);
    final best = _candidates.firstOrNull;
    String title;
    String subtitle;
    Color? titleColor;
    ImageProvider? matchImage;
    var matchIcon = Icons.person;
    var showCandidates = true;
    if (!analysis.isLive) {
      // Never identify a presentation attack.
      title = 'Spoof detected';
      subtitle = 'The liveness check failed, so the face was not identified.';
      titleColor = AppColors.spoof;
      matchIcon = Icons.error_outline;
      showCandidates = false;
    } else if (_enrolled == 0) {
      title = 'No one is enrolled yet';
      subtitle = 'Enroll a face first, then identify.';
      showCandidates = false;
    } else if (best != null && best.score >= Config.matchThreshold) {
      title = best.person.name;
      titleColor = AppColors.live;
      subtitle = 'Match score ${best.score.toStringAsFixed(2)} '
          '(threshold ${Config.matchThreshold.toStringAsFixed(2)})';
      matchImage = FileImage(best.person.thumbnail);
    } else {
      title = 'Unknown person';
      subtitle = 'No enrolled person scored above ${Config.matchThreshold.toStringAsFixed(2)}.';
    }
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        _Labeled('Photo', FaceThumb(image: MemoryImage(analysis.faceCrop!))),
        _Labeled('Best match', FaceThumb(image: matchImage, icon: matchIcon)),
      ]),
      const SizedBox(height: 16),
      Text(title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(color: titleColor, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 16),
      ScorePills(liveness: analysis.liveness!, sharpness: analysis.sharpness!),
      if (analysis.attributes != null) ...[
        const SizedBox(height: 16),
        AttributesCard(analysis.attributes!, mirrored: widget.input.mirrored),
      ],
      if (showCandidates) ...[
        const SizedBox(height: 16),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                  'Top matches · $_enrolled ${_enrolled == 1 ? 'person' : 'people'} searched in '
                  '${_searchMillis.toStringAsFixed(1)} ms',
                  style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              for (final c in _candidates)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Expanded(flex: 3, child: Text(c.person.name, overflow: TextOverflow.ellipsis)),
                    Expanded(
                      flex: 4,
                      child: LinearProgressIndicator(
                        value: c.score,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: c.score >= Config.matchThreshold ? AppColors.live : AppColors.neutralBar,
                      ),
                    ),
                    SizedBox(
                        width: 48,
                        child: Text(c.score.toStringAsFixed(2), textAlign: TextAlign.end)),
                  ]),
                ),
            ]),
          ),
        ),
      ],
      const SizedBox(height: 20),
      FilledButton(
        onPressed: () => Navigator.pop(context),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
        child: const Text('Done'),
      ),
    ]);
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.child);

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(children: [
        child,
        const SizedBox(height: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium),
      ]);
}
