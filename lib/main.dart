import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'config.dart';
import 'data/demo_repo.dart';
import 'screens/auth.dart';
import 'screens/home.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupError;
  if (!AppConfig.demoMode) {
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: AppConfig.apiKey,
          appId: AppConfig.appId,
          messagingSenderId: AppConfig.senderId,
          projectId: AppConfig.projectId,
          databaseURL: AppConfig.dbUrl,
          authDomain: AppConfig.authDomain,
        ),
      );
      // Keep a copy on the phone so the list still opens with no signal,
      // and taps made offline are sent when the connection comes back.
      // (The iPhone web version keeps its copy only while open.)
      if (!kIsWeb) {
        FirebaseDatabase.instance.setPersistenceEnabled(true);
        FirebaseDatabase.instance
            .setPersistenceCacheSizeBytes(40 * 1024 * 1024);
      }
    } catch (e) {
      startupError = e.toString();
    }
  }
  final demo = AppConfig.demoMode ? await DemoRepo.load() : null;
  runApp(VoteDayApp(startupError: startupError, demo: demo));
}

class VoteDayApp extends StatefulWidget {
  const VoteDayApp({super.key, this.startupError, this.demo});
  final String? startupError;
  final DemoRepo? demo;

  @override
  State<VoteDayApp> createState() => _VoteDayAppState();
}

class _VoteDayAppState extends State<VoteDayApp> {
  @override
  Widget build(BuildContext context) {
    Widget home;
    if (widget.startupError != null) {
      home = _StartupError(message: widget.startupError!);
    } else if (widget.demo != null) {
      home = HomeScreen(repo: widget.demo!, isAdmin: true);
    } else {
      home = const AuthGate();
    }
    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: home,
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.message});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: ink),
              const SizedBox(height: 12),
              const Text('Could not connect to the database',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              const Text(
                'Check the FB_ secrets in GitHub and rebuild the app.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              SelectableText(message,
                  style: const TextStyle(fontSize: 12, color: muted)),
            ],
          ),
        ),
      ),
    );
  }
}
