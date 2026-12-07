import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'face_sdk.dart';

import 'identify_screen.dart';
import 'sdk.dart';
import 'ui.dart';
import 'verify_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Sdk.init();
  runApp(const QuickstartApp());
}

class QuickstartApp extends StatelessWidget {
  const QuickstartApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: Sdk.isPro ? 'Face SDK Pro Quickstart' : 'Face SDK Quickstart',
        theme: ThemeData(colorSchemeSeed: const Color(0xFF1F5FC9), useMaterial3: true),
        home: const HomeScreen(),
      );
}

/// License state, then 1:1 verification or 1:N identification.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _status = 'Checking…';
  String _details = '';
  Color _color = Colors.grey;

  @override
  void initState() {
    super.initState();
    _checkLicense();
  }

  /// QsvFace.create (inside Sdk.get) activates the license and loads the models. It throws
  /// FaceException if the license cannot be used.
  Future<void> _checkLicense() async {
    try {
      final qsv = await Sdk.get();
      if (!mounted) return;
      setState(() {
        _status = 'Activated';
        _color = Ui.live;
        _details = 'QsvFace.create(license)\n→ license activated, models loaded '
            '(${qsv.edition == FaceSdkEdition.pro ? 'Face SDK Pro' : 'Face SDK'})';
      });
    } on FaceException catch (error) {
      if (!mounted) return;
      setState(() {
        _status = 'Not activated';
        _color = Ui.spoof;
        _details = 'QsvFace.create(license)\nthrows FaceException ${error.code.name}\n'
            '${error.message}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pro = Sdk.isPro;
    return Scaffold(
      appBar: AppBar(title: Text(pro ? 'Face SDK Pro Quickstart' : 'Face SDK Quickstart')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        const Text('Shows the Face SDK calls step by step. Each screen lists every call it '
            'makes and what the SDK returned.'),
        const SizedBox(height: 12),
        CodeBlock('qsv   = await QsvFace.create(license)\n'
            'image = await FaceImage.fromFile(path)\n'
            'faces = await qsv.detect(image)\n'
            'live  = await qsv.checkLiveness(image, face)\n'
            't     = await qsv.extractTemplate(image, face)\n'
            '${pro ? 'attrs = await qsv.analyzeAttributes(image, face)\n' : ''}'
            'score = FaceTemplate.verify(t1, t2)'),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('LICENSE', style: Theme.of(context).textTheme.labelMedium),
              const SizedBox(height: 4),
              Text(_status,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(color: _color)),
              if (_details.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(_details, style: Ui.mono),
              ],
            ]),
          ),
        ),
        const SizedBox(height: 16),
        _NavCard(
          title: '1:1 Verification',
          summary: 'Compare two photos: are they the same person?',
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const VerifyScreen())),
        ),
        _NavCard(
          title: '1:N Identification',
          summary: 'Enroll a few faces, then find who is in a new photo.',
          onTap: () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const IdentifyScreen())),
        ),
      ]),
    );
  }
}

class _NavCard extends StatelessWidget {
  const _NavCard({required this.title, required this.summary, required this.onTap});

  final String title;
  final String summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(summary),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}
