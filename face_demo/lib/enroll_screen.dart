import 'package:material_ui/material_ui.dart';

import 'batch.dart';
import 'config.dart';
import 'face_analysis.dart';
import 'face_store.dart';
import 'names.dart';
import 'photo_input.dart';
import 'services.dart';
import 'ui.dart';

/// Analyzes a photo and enrolls its face under a name.
class EnrollScreen extends StatefulWidget {
  const EnrollScreen({super.key, required this.input});

  final PhotoInput input;

  @override
  State<EnrollScreen> createState() => _EnrollScreenState();
}

class _EnrollScreenState extends State<EnrollScreen> {
  final _name = TextEditingController();
  final _nameFocus = FocusNode();
  FaceAnalysis? _analysis;
  String? _error;
  String? _similarHint;
  List<String> _names = [];
  bool _saving = false;
  String? _nameError;
  List<EnrollOutcome>? _batch;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() => _nameError = null));
    _analyze();
  }

  @override
  void dispose() {
    _name.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  Future<void> _analyze() async {
    try {
      final qsv = await Services.sdk();
      final image = await widget.input.open();
      FaceAnalysis? result;
      List<EnrollOutcome>? batch;
      try {
        if ((await qsv.detect(image)).length > 1) {
          batch = await batchEnroll(image, mirror: widget.input.mirrored);
        } else {
          result = await FaceAnalysis.run(qsv, image, mirrorCrop: widget.input.mirrored);
        }
      } finally {
        await image.dispose();
      }
      final store = await Services.store();
      if (!mounted) return;
      if (batch != null) {
        setState(() => _batch = batch);
        return;
      }
      if (result == null) return;
      switch (result.status) {
        case AnalysisStatus.noFace:
          setState(() => _error = 'No face was found in this photo.');
          return;
        case AnalysisStatus.multipleFaces:
          setState(() => _error = 'More faces were found than expected.');
          return;
        case AnalysisStatus.ok:
          break;
      }
      final best = store.search(result.template!, 1).firstOrNull;
      final similar = best != null && best.score >= Config.matchThreshold ? store.get(best.id) : null;
      _names = store.people.map((p) => p.name).toList();
      setState(() {
        _analysis = result;
        if (similar != null) {
          // Probably someone already enrolled: suggest adding this photo to them.
          _similarHint = 'This looks like ${similar.name} (score ${best!.score.toStringAsFixed(2)}). '
              'Saving under the same name adds this photo to them.';
          _name.text = similar.name;
        } else {
          _name.text = Names.random(_names);
        }
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = errorText(error));
    }
  }

  Future<void> _enroll() async {
    final analysis = _analysis;
    if (analysis == null || _saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Enter a name');
      return;
    }
    setState(() => _saving = true);
    try {
      final store = await Services.store();
      final existing = store.findByName(name) != null;
      final Person person = await store.enroll(name, analysis.template!, analysis.faceCrop!);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(existing
              ? 'Added photo ${person.photoCount} for ${person.name}'
              : '${person.name} enrolled')));
      Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(error))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final analysis = _analysis;
    return Scaffold(
      appBar: AppBar(title: const Text('Enroll face')),
      body: _batch != null
          ? BatchEnrollResults(outcomes: _batch!, onDone: () => Navigator.pop(context, true))
          : _error != null
          ? ErrorView(_error!)
          : analysis == null
              ? const _Progress()
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Center(child: FaceThumb(image: MemoryImage(analysis.faceCrop!), size: 180)),
                  const SizedBox(height: 16),
                  ScorePills(liveness: analysis.liveness!, sharpness: analysis.sharpness!),
                  if (analysis.attributes != null) ...[
                    const SizedBox(height: 16),
                    AttributesCard(analysis.attributes!, mirrored: widget.input.mirrored),
                  ],
                  if (_similarHint != null) ...[
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(padding: const EdgeInsets.all(12), child: Text(_similarHint!)),
                    ),
                  ],
                  const SizedBox(height: 20),
                  // Suggests enrolled names: saving under one adds this photo to that person.
                  RawAutocomplete<String>(
                    textEditingController: _name,
                    focusNode: _nameFocus,
                    optionsBuilder: (value) => _names.where(
                        (n) => n.toLowerCase().contains(value.text.trim().toLowerCase())),
                    optionsViewBuilder: (context, onSelected, options) => Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4,
                        borderRadius: BorderRadius.circular(8),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 220, maxWidth: 360),
                          child: ListView(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            children: [
                              for (final n in options)
                                ListTile(title: Text(n), onTap: () => onSelected(n)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    fieldViewBuilder: (context, controller, focus, onSubmit) {
                      return TextField(
                        controller: controller,
                        focusNode: focus,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Name',
                          errorText: _nameError,
                          border: const OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _enroll(),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving || _name.text.trim().isEmpty ? null : _enroll,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: const Text('Enroll'),
                  ),
                ]),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress();

  @override
  Widget build(BuildContext context) => const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Analyzing face…'),
        ]),
      );
}
