import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'services.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Services.init();
  runApp(const FaceDemoApp());
}

class FaceDemoApp extends StatelessWidget {
  const FaceDemoApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: Services.isPro ? 'Face Demo Pro' : 'Face Demo',
        theme: appTheme(Brightness.light),
        darkTheme: appTheme(Brightness.dark),
        home: const HomeScreen(),
      );
}
