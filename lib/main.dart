import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/store.dart';
import 'screens/home_shell.dart';
import 'screens/onboarding.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait everywhere except the camera form check, which unlocks itself.
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await store.load();
  runApp(const SportivaApp());
}

class SportivaApp extends StatelessWidget {
  const SportivaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sportiva',
      debugShowCheckedModeBanner: false,
      theme: buildSportivaTheme(),
      home: store.hasProfile ? const HomeShell() : const WelcomeScreen(),
    );
  }
}
