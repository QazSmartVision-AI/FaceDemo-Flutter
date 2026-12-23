import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';

import 'capture_screen.dart';
import 'enroll_screen.dart';
import 'enrolled_screen.dart';
import 'identify_screen.dart';
import 'live_identify_screen.dart';
import 'photo_input.dart';
import 'quickstart_screen.dart';
import 'services.dart';
import 'ui.dart';

/// Home: Enroll, Identify, the enrolled faces and the license state.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  FaceException? _licenseError;
  bool _licenseChecked = false;
  int _enrolled = 0;
  String _appId = '';

  @override
  void initState() {
    super.initState();
    _refresh();
    QsvFace.applicationId().then((id) => setState(() => _appId = id));
  }

  /// Loads the SDK (which activates the license) and counts the enrolled people.
  Future<void> _refresh() async {
    try {
      await Services.sdk();
      _licenseError = null;
    } on FaceException catch (error) {
      _licenseError = error;
    }
    final store = await Services.store();
    if (!mounted) return;
    setState(() {
      _licenseChecked = true;
      _enrolled = store.size;
    });
  }

  Future<void> _open(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    _refresh();
  }

  Future<void> _chooseSource({required bool identify}) async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(identify ? 'Identify face' : 'Enroll face',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          if (identify)
            ListTile(
              leading: const Icon(Icons.videocam_outlined),
              title: const Text('Live camera'),
              onTap: () => Navigator.pop(context, 2),
            ),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, 0),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, 1),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 2) return _open(const LiveIdentifyScreen());
    PhotoInput? input;
    if (choice == 0) {
      input = await Navigator.push<PhotoInput>(
          context, MaterialPageRoute(builder: (_) => const CaptureScreen()));
    } else {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery, requestFullMetadata: false);
      if (file != null) input = PhotoInput.file(file.path);
    }
    if (input == null || !mounted) return;
    await _open(identify ? IdentifyScreen(input: input) : EnrollScreen(input: input));
  }

  void _showLicenseDetails() {
    final error = _licenseError;
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Face SDK license'),
        content: Text(error == null
            ? 'Status: Activated\nThis app: $_appId'
            : 'Status: Not activated (${error.code.name})\n${error.message}\nThis app: $_appId'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final tall = MediaQuery.sizeOf(context).height >= 720;
    final active = _licenseChecked && _licenseError == null;
    final licenseColor = !_licenseChecked
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : active
            ? AppColors.live
            : AppColors.spoof;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          padding: EdgeInsets.fromLTRB(24, top + (tall ? 14 : 12), 24, tall ? 18 : 16),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [AppColors.brandPrimary, AppColors.brandBright],
            ),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Row(children: [
              BrandLogo(size: 40),
              SizedBox(width: 12),
              Text('QazSmartVision.AI',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            Text(Services.isPro ? 'Face Demo Pro' : 'Face Demo',
                style: TextStyle(
                    color: Colors.white, fontSize: tall ? 36 : 28, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(
                Services.isPro
                    ? 'On-device face recognition, liveness detection and face attributes'
                    : 'On-device face recognition with liveness detection',
                style: TextStyle(color: AppColors.brandAccent, fontSize: tall ? 16 : 14, height: 1.4)),
          ]),
        ),
        Padding(
          padding: EdgeInsets.all(tall ? 20 : 16),
          child: Column(children: [
            _HomeCard(
              icon: Icons.person_add_alt_1_outlined,
              title: 'Enroll face',
              subtitle: 'Add a person from a photo or the camera',
              onTap: () => _chooseSource(identify: false),
            ),
            _HomeCard(
              icon: Icons.face_retouching_natural_outlined,
              title: 'Identify face',
              subtitle: 'Recognize a person live or from a photo',
              onTap: () => _chooseSource(identify: true),
            ),
            _HomeCard(
              icon: Icons.groups_outlined,
              title: 'Enrolled faces',
              subtitle: '$_enrolled ${_enrolled == 1 ? 'person' : 'people'}',
              onTap: () => _open(const EnrolledScreen()),
            ),
            _HomeCard(
              icon: Icons.menu_book_outlined,
              title: 'Quickstart',
              subtitle: 'Add the SDK, read a first result',
              onTap: () => _open(const QuickstartScreen()),
            ),
            _HomeCard(
              icon: active ? Icons.verified_user_outlined : Icons.error_outline,
              iconColor: licenseColor,
              title: 'License',
              subtitle: !_licenseChecked
                  ? 'Checking…'
                  : active
                      ? 'Activated'
                      : 'Not activated · ${_licenseError!.message}',
              subtitleColor: licenseColor,
              onTap: _licenseChecked ? _showLicenseDetails : null,
            ),
          ]),
        ),
      ]),
    );
  }
}

class _HomeCard extends StatelessWidget {
  const _HomeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
    this.iconColor,
    this.subtitleColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Color? iconColor;
  final Color? subtitleColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tall = MediaQuery.sizeOf(context).height >= 720;
    final iconSize = tall ? 52.0 : 48.0;
    return Card(
      margin: EdgeInsets.only(bottom: tall ? 10 : 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(tall ? 16 : 14),
          child: Row(children: [
            Container(
              width: iconSize,
              height: iconSize,
              decoration: BoxDecoration(
                color: (iconColor ?? scheme.primary).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor ?? scheme.primary),
            ),
            SizedBox(width: tall ? 16 : 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: subtitleColor ?? scheme.onSurfaceVariant)),
              ]),
            ),
            Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}
