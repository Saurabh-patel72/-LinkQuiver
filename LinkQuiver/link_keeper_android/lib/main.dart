import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'screens/app_shell.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const LinkNestApp());
}

class LinkNestApp extends StatelessWidget {
  const LinkNestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LinkNest',
      theme: AppTheme.lightTheme,
      home: const AppShell(),
      debugShowCheckedModeBanner: false,
    );
  }
}
