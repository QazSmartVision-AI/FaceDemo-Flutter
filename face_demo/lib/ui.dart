import 'package:material_ui/material_ui.dart';
import 'face_sdk.dart';

import 'config.dart';

/// Brand and status colors (from the QazSmartVision.ai logo: navy to sky blue).
class AppColors {
  static const brandPrimary = Color(0xFF0A2A5C);
  static const brandBright = Color(0xFF2F74E0);
  static const brandAccent = Color(0xFFA9D0F5);
  static const primary = Color(0xFF1F5FC9);
  static const live = Color(0xFF1B7F3B);
  static const liveContainer = Color(0xFFD3F5DC);
  static const spoof = Color(0xFFBA1A1A);
  static const spoofContainer = Color(0xFFFFDAD6);
  static const unknown = Color(0xFFE39B00);
  static const neutralBar = Color(0xFF8A9397);

  // Camera overlays: light text on dark glass.
  static const cameraPanel = Color(0xA6101418);
  static const cameraPanelStroke = Color(0x26FFFFFF);
  static const cameraOnPanelVariant = Color(0xC7FFFFFF);
  static const cameraLive = Color(0xFF6DD58C);
  static const cameraSpoof = Color(0xFFFFB4AB);
}

ThemeData appTheme(Brightness brightness) => ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: brightness),
    );

/// "Live · 0.95" or "Spoof · 0.31" in green or red.
class LivenessPill extends StatelessWidget {
  const LivenessPill(this.score, {super.key, this.onDark = false});

  final double score;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final live = score >= Config.livenessThreshold;
    final color = onDark
        ? (live ? AppColors.cameraLive : AppColors.cameraSpoof)
        : (live ? AppColors.live : AppColors.spoof);
    return _Pill(
      icon: live ? Icons.verified : Icons.error_outline,
      text: '${live ? 'Live' : 'Spoof'} · ${score.toStringAsFixed(2)}',
      color: color,
      background: onDark
          ? Colors.white.withValues(alpha: 0.12)
          : (live ? AppColors.liveContainer : AppColors.spoofContainer),
    );
  }
}

/// "Sharpness · 62" (OFIQ, 0..100).
class SharpnessPill extends StatelessWidget {
  const SharpnessPill(this.sharpness, {super.key, this.onDark = false});

  final double sharpness;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _Pill(
      icon: Icons.center_focus_strong_outlined,
      text: 'Sharpness · ${sharpness.toStringAsFixed(0)}',
      color: onDark ? Colors.white : scheme.onSecondaryContainer,
      background: onDark ? Colors.white.withValues(alpha: 0.12) : scheme.secondaryContainer,
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color, required this.background});

  final IconData icon;
  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(100)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
      );
}

/// Liveness and sharpness side by side.
class ScorePills extends StatelessWidget {
  const ScorePills({super.key, required this.liveness, required this.sharpness, this.onDark = false});

  final double liveness;
  final double sharpness;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          LivenessPill(liveness, onDark: onDark),
          SharpnessPill(sharpness, onDark: onDark),
        ],
      );
}

/// Face attributes (Face Demo Pro). [mirrored] is true when the image is shown mirrored (front
/// camera), so left/right and the signs of yaw and roll match what the user sees.
class AttributesView extends StatelessWidget {
  const AttributesView(this.a, {super.key, this.mirrored = false, this.onDark = false});

  final FaceAttributes a;
  final bool mirrored;
  final bool onDark;

  static String _name(Enum e) => e.name[0].toUpperCase() + e.name.substring(1);

  static String describePose(double yaw, double pitch, double roll) {
    final parts = <String>[
      if (yaw.abs() >= 15) yaw > 0 ? 'turned right' : 'turned left',
      if (pitch.abs() >= 15) pitch > 0 ? 'looking up' : 'looking down',
      if (roll.abs() >= 15) 'head tilted',
    ];
    if (parts.isEmpty) return 'Facing the camera';
    final text = parts.join(', ');
    return text[0].toUpperCase() + text.substring(1);
  }

  static String formatPose(double yaw, double pitch, double roll) {
    String s(double v) => '${v.round() >= 0 ? '+' : '−'}${v.round().abs()}°';
    return 'Y ${s(yaw)}  P ${s(pitch)}  R ${s(roll)}';
  }

  @override
  Widget build(BuildContext context) {
    final leftOpen = mirrored ? a.isImageRightEyeOpen : a.isImageLeftEyeOpen;
    final rightOpen = mirrored ? a.isImageLeftEyeOpen : a.isImageRightEyeOpen;
    final yaw = mirrored ? -a.yaw : a.yaw;
    final roll = mirrored ? -a.roll : a.roll;
    final eyes = leftOpen && rightOpen
        ? 'Open'
        : !leftOpen && !rightOpen
            ? 'Closed'
            : leftOpen
                ? 'Right closed'
                : 'Left closed';
    final items = [
      ('Est. age', '${a.ageYears.round()}'),
      ('Gender', _name(a.gender)),
      ('Expression', _name(a.emotion)),
      ('Mask', a.hasMask ? 'Worn' : 'None'),
      ('Eyewear', a.hasGlasses ? 'Glasses' : 'None'),
      ('Eyes', eyes),
    ];
    final scheme = Theme.of(context).colorScheme;
    final label = TextStyle(
        fontSize: 12, color: onDark ? AppColors.cameraOnPanelVariant : scheme.onSurfaceVariant);
    final value = TextStyle(
        fontSize: 15, fontWeight: FontWeight.w600, color: onDark ? Colors.white : scheme.onSurface);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth - 16) / 3;
        return Wrap(spacing: 8, runSpacing: 10, children: [
          for (final (l, v) in items)
            SizedBox(
              width: width,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l, style: label),
                Text(v, style: value, overflow: TextOverflow.ellipsis),
              ]),
            ),
        ]);
      }),
      const SizedBox(height: 10),
      Text('Head pose', style: label),
      Row(children: [
        Expanded(child: Text(describePose(yaw, a.pitch, roll), style: value)),
        Text(formatPose(yaw, a.pitch, roll),
            style: label.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
    ]);
  }
}

/// A card with the attributes, titled "Face attributes".
class AttributesCard extends StatelessWidget {
  const AttributesCard(this.attributes, {super.key, this.mirrored = false});

  final FaceAttributes attributes;
  final bool mirrored;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Face attributes', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 12),
            AttributesView(attributes, mirrored: mirrored),
          ]),
        ),
      );
}

/// A rounded square face image, or a placeholder.
class FaceThumb extends StatelessWidget {
  const FaceThumb({super.key, this.image, this.size = 140, this.icon = Icons.person});

  final ImageProvider? image;
  final double size;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.14),
      child: Container(
        width: size,
        height: size,
        color: scheme.surfaceContainerHighest,
        child: image == null
            ? Icon(icon, size: size * 0.5, color: scheme.onSurfaceVariant)
            : Image(image: image!, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }
}

/// A full-screen error with a button back.
class ErrorView extends StatelessWidget {
  const ErrorView(this.message, {super.key, this.button = 'Choose another photo'});

  final String message;
  final String button;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, size: 48, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
            const SizedBox(height: 24),
            FilledButton.tonal(onPressed: () => Navigator.pop(context), child: Text(button)),
          ]),
        ),
      );
}

/// The QazSmartVision mark: a gradient tile with a magnifier and a spark.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _LogoPainter());
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    final tile = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 40, 40), const Radius.circular(12));
    canvas.drawRRect(
        tile,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-0.7, -1),
            end: Alignment(0.7, 1),
            colors: [AppColors.brandAccent, AppColors.brandBright, AppColors.brandPrimary],
          ).createShader(const Rect.fromLTWH(0, 0, 40, 40)));
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.6
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(const Offset(18.5, 18.5), 9, stroke);
    canvas.drawLine(const Offset(21.8, 21.8), const Offset(29.4, 29.4), stroke);
    final spark = Path()
      ..moveTo(18.5, 13.6)
      ..cubicTo(18.95, 16.9, 20.1, 18.05, 23.4, 18.5)
      ..cubicTo(20.1, 18.95, 18.95, 20.1, 18.5, 23.4)
      ..cubicTo(18.05, 20.1, 16.9, 18.95, 13.6, 18.5)
      ..cubicTo(16.9, 18.05, 18.05, 16.9, 18.5, 13.6)
      ..close();
    canvas.drawPath(spark, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

String errorText(Object error) =>
    error is FaceException ? error.message : 'Something went wrong: $error';
