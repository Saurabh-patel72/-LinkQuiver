import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/telemetry_service.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.data == null) {
          return const LoginScreen();
        }

        return const SessionTracker(child: HomeScreen());
      },
    );
  }
}

class SessionTracker extends StatefulWidget {
  final Widget child;

  const SessionTracker({super.key, required this.child});

  @override
  State<SessionTracker> createState() => _SessionTrackerState();
}

class _SessionTrackerState extends State<SessionTracker>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    TelemetryService.instance.startSession();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    TelemetryService.instance.endSession();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      TelemetryService.instance.startSession();
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.inactive) {
      TelemetryService.instance.endSession();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
