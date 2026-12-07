import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'camera_frames.dart';
import 'camera_view.dart';
import 'config.dart';
import 'face_analysis.dart';
import 'face_store.dart';
import 'live_match_screen.dart';
import 'services.dart';
import 'ui.dart';

/// Real-time 1:N identification. For every camera frame with exactly one face it checks
/// liveness, extracts a template and searches the enrolled faces. Each frame is identified on
/// its own; liveness is smoothed over a few frames.
///
/// Two modes: "Real-time" keeps analyzing; "Stop on match" stops once a live face is
/// identified as an enrolled person and opens [LiveMatchScreen]. "Scan again" there resumes;
/// "Done" closes this screen too.
class LiveIdentifyScreen extends StatefulWidget {
  const LiveIdentifyScreen({super.key});

  @override
  State<LiveIdentifyScreen> createState() => _LiveIdentifyScreenState();
}

/// What the bottom panel shows for one frame.
class _Result {
  const _Result({
    required this.enrolled,
    required this.live,
    required this.liveness,
    required this.sharpness,
    required this.bestScore,
    this.person,
    this.attributes,
  });

  final int enrolled;
  final bool live;
  final double liveness;
  final double sharpness;
  final double bestScore;
  final Person? person;
  final FaceAttributes? attributes;
}

class _LiveIdentifyScreenState extends State<LiveIdentifyScreen> with WidgetsBindingObserver {
  static const _prefStopOnMatch = 'stopOnMatch';

  late final FaceCamera _camera = FaceCamera(_onFrame);
  String? _error;
  bool _stopOnMatch = true;

  /// True while a match is shown; frames are skipped.
  bool _holding = false;

  /// Bumped by [_resume], so a match found before it is not shown after it.
  int _session = 0;

  double _smoothedLiveness = -1;

  // Shown on screen.
  List<FaceBox> _boxes = [];
  int _imageWidth = 0, _imageHeight = 0;
  String? _hint = 'Look at the camera';
  _Result? _result;
  String _stats = '';
  DateTime? _lastFrameAt;
  double _fps = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SharedPreferences.getInstance().then((prefs) {
      if (mounted) setState(() => _stopOnMatch = prefs.getBool(_prefStopOnMatch) ?? true);
    });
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
    } else if (state == AppLifecycleState.resumed && _camera.controller == null) {
      _open();
    }
  }

  Future<void> _open() async {
    final error = await _camera.open();
    if (mounted) setState(() => _error = error);
  }

  /// Switches mode, remembers it and, when leaving "Stop on match", drops a held result.
  void _setMode(bool stop) {
    setState(() => _stopOnMatch = stop);
    SharedPreferences.getInstance().then((prefs) => prefs.setBool(_prefStopOnMatch, stop));
    if (!stop) _resume();
  }

  /// Clears the shown result and analyzes again (the smoothed liveness is kept).
  void _resume() {
    _session++;
    _holding = false;
    setState(() {
      _boxes = [];
      _result = null;
    });
  }

  Future<void> _onFrame(CameraImage frame, CameraDescription camera) async {
    if (_holding || !mounted) return;
    final start = DateTime.now();
    final session = _session;
    final mirrored = camera.lensDirection == CameraLensDirection.front;

    FaceImage? image;
    try {
      final qsv = await Services.sdk();
      final store = await Services.store();
      image = await CameraFrames.toFaceImage(frame, camera);
      final faces = await qsv.detect(image);
      final width = image.width, height = image.height;

      if (faces.length != 1) {
        _show(start, () {
          _imageWidth = width;
          _imageHeight = height;
          _boxes = [for (final f in faces) FaceBox(f.bounds, AppColors.brandAccent)];
          _result = null;
          _hint = faces.isEmpty ? 'Look at the camera' : 'Only one face at a time, please';
        });
        return;
      }

      final face = faces.first;
      final liveness = (await qsv.checkLiveness(image, face)).score;
      _smoothedLiveness = _smoothedLiveness < 0
          ? liveness
          : (1 - Config.livenessSmoothing) * _smoothedLiveness + Config.livenessSmoothing * liveness;
      final live = _smoothedLiveness >= Config.livenessThreshold;

      final template = await qsv.extractTemplate(image, face);
      final attributes = Services.isPro ? await qsv.analyzeAttributes(image, face) : null;
      // This frame's best match, if it scores above the threshold.
      final best = store.search(template, 1).firstOrNull;
      final bestScore = best?.score ?? 0;
      final person = best != null && best.score >= Config.matchThreshold ? store.get(best.id) : null;
      final result = _Result(
        enrolled: store.size,
        live: live,
        liveness: _smoothedLiveness,
        sharpness: face.sharpness,
        bestScore: bestScore,
        person: person,
        attributes: attributes,
      );
      final (label, color) = !live
          ? ('Spoof', AppColors.spoof)
          : person != null
              ? (person.name, AppColors.live)
              : ('Unknown person', AppColors.unknown);

      // In "Stop on match" mode, a live enrolled match ends analysis and opens the result.
      LiveMatch? match;
      if (_stopOnMatch && live && person != null) {
        _holding = true;
        match = LiveMatch(
          faceCrop: await image.cropJpeg(faceSquare(face.bounds, image), mirror: mirrored),
          person: person,
          score: bestScore,
          liveness: _smoothedLiveness,
          sharpness: face.sharpness,
          attributes: attributes,
          mirrored: mirrored,
        );
      }
      _show(start, () {
        _imageWidth = width;
        _imageHeight = height;
        _boxes = [FaceBox(face.bounds, color, label)];
        _hint = null;
        _result = result;
      });
      if (match != null && session == _session && mounted) _openMatch(match);
    } on FaceException catch (error) {
      if (error.code.name.startsWith('license')) _show(start, () => _error = error.message);
    } finally {
      await image?.dispose();
    }
  }

  Future<void> _openMatch(LiveMatch match) async {
    final done = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => LiveMatchScreen(match: match)));
    if (!mounted) return;
    if (done ?? false) {
      Navigator.pop(context);
    } else {
      _resume();
    }
  }

  /// Applies a UI update and refreshes the frame-rate readout.
  void _show(DateTime frameStart, VoidCallback update) {
    if (!mounted) return;
    final now = DateTime.now();
    final last = _lastFrameAt;
    if (last != null) {
      final instant = 1000 / now.difference(last).inMilliseconds.clamp(1, 100000);
      _fps = _fps == 0 ? instant : 0.8 * _fps + 0.2 * instant;
    }
    _lastFrameAt = now;
    setState(() {
      update();
      _stats = '${_fps.toStringAsFixed(1)} fps · ${now.difference(frameStart).inMilliseconds} ms';
    });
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
        SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(children: [
                GlassButton(icon: Icons.close, tooltip: 'Close', onPressed: () => Navigator.pop(context)),
                const Spacer(),
                _ModeToggle(stopOnMatch: _stopOnMatch, onChanged: _setMode),
                const Spacer(),
                GlassButton(
                  icon: Icons.cameraswitch_outlined,
                  tooltip: 'Switch camera',
                  onPressed: () {
                    _camera.front = !_camera.front;
                    _resume();
                    _open();
                  },
                ),
              ]),
            ),
            if (_stats.isNotEmpty)
              Text(_stats, style: const TextStyle(color: AppColors.cameraOnPanelVariant, fontSize: 12)),
            const SizedBox(height: 8),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white)),
              )
            else if (_hint != null)
              CameraHint(_hint!),
            const Spacer(),
            if (_result != null) _Panel(_result!, mirrored: _camera.front),
          ]),
        ),
      ]),
    );
  }
}

/// "Real-time | Stop on match" on dark glass.
class _ModeToggle extends StatelessWidget {
  const _ModeToggle({required this.stopOnMatch, required this.onChanged});

  final bool stopOnMatch;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget option(String text, bool selected, bool value) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: selected ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(100),
            ),
            child: Text(text,
                style: TextStyle(
                    color: selected ? AppColors.brandPrimary : Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 13)),
          ),
        );
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        option('Real-time', !stopOnMatch, false),
        option('Stop on match', stopOnMatch, true),
      ]),
    );
  }
}

/// The bottom panel: who this is, liveness, sharpness and (Pro) attributes.
class _Panel extends StatelessWidget {
  const _Panel(this.result, {required this.mirrored});

  final _Result result;
  final bool mirrored;

  @override
  Widget build(BuildContext context) {
    final person = result.person;
    final (String title, Color color, String detail, ImageProvider? photo, IconData icon) = !result.live
        ? ('Spoof detected', AppColors.cameraSpoof,
            'The liveness check failed, so the face was not identified.', null, Icons.error_outline)
        : result.enrolled == 0
            ? ('No one is enrolled yet', Colors.white, 'Enroll a face first, then identify.', null, Icons.person)
            : person != null
                ? (person.name, AppColors.cameraLive,
                    'Match score ${result.bestScore.toStringAsFixed(2)} '
                        '(threshold ${Config.matchThreshold.toStringAsFixed(2)})',
                    FileImage(person.thumbnail), Icons.person)
                : ('Unknown person', Colors.white,
                    'Closest score ${result.bestScore.toStringAsFixed(2)} '
                        '(threshold ${Config.matchThreshold.toStringAsFixed(2)})',
                    null, Icons.person);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cameraPanel,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cameraPanelStroke),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          FaceThumb(image: photo, size: 56, icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(detail, style: const TextStyle(color: AppColors.cameraOnPanelVariant, fontSize: 13)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          LivenessPill(result.liveness, onDark: true),
          SharpnessPill(result.sharpness, onDark: true),
        ]),
        if (result.attributes != null) ...[
          const SizedBox(height: 12),
          AttributesView(result.attributes!, mirrored: mirrored, onDark: true),
        ],
      ]),
    );
  }
}
