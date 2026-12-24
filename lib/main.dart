import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'core/theme.dart';
import 'firebase_options.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/svc.dart';
import 'widgets/bondhon_logo.dart';

final themeMode = ValueNotifier<ThemeMode>(ThemeMode.system);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (!kIsWeb) {
    // App Check (Play Integrity on Android, App Attest/DeviceCheck on iOS).
    await FirebaseAppCheck.instance.activate(
      androidProvider: kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      appleProvider: kDebugMode ? AppleProvider.debug : AppleProvider.appAttestWithDeviceCheckFallback,
    );
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (e, s) {
      FirebaseCrashlytics.instance.recordError(e, s, fatal: true);
      return true;
    };
  }
  runApp(const BondhonApp());
}

class BondhonApp extends StatelessWidget {
  const BondhonApp({super.key});
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
        valueListenable: themeMode,
        builder: (_, mode, __) => MaterialApp(
          title: 'Bondhon',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          home: const AuthGate(),
        ),
      );
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (_, snap) {
          if (snap.connectionState == ConnectionState.waiting) return const _Splash();
          final u = snap.data;
          if (u == null) return const AuthScreen();
          return _StatusGate(key: ValueKey(u.uid), uid: u.uid);
        },
      );
}

/// Blocks suspended / banned / deactivated accounts, otherwise shows the app.
class _StatusGate extends StatelessWidget {
  final String uid;
  const _StatusGate({super.key, required this.uid});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
        builder: (ctx, s) {
          if (s.hasError) return _Message(text: 'Could not load your account.', actions: {'Log out': Svc.signOut});
          if (!s.hasData) return const _Splash();
          if (!s.data!.exists) return const _Splash(); // profile is being created
          final status = s.data!.data()!['status'] as String? ?? 'active';
          if (status == 'deactivated') {
            return _Message(text: 'Your account is deactivated.', actions: {
              'Reactivate': () => Svc.call('reactivateMyAccount'),
              'Log out': Svc.signOut,
            });
          }
          if (status == 'suspended' || status == 'banned') {
            return _Message(text: 'Your account is $status. Contact support for help.', actions: {'Log out': Svc.signOut});
          }
          return const HomeShell();
        },
      );
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [bondhonPink, bondhonPurple], begin: Alignment.topLeft, end: Alignment.bottomRight)),
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: const BondhonLogo(size: 96),
              ),
              const SizedBox(height: 18),
              const Text('BONDHON', style: TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: 3)),
              const SizedBox(height: 4),
              const Text('Sobai Ek Sathe', style: TextStyle(color: Colors.white70, fontSize: 16, letterSpacing: 1)),
            ]),
          ),
        ),
      );
}

class _Message extends StatelessWidget {
  final String text;
  final Map<String, Future<void> Function()> actions;
  const _Message({required this.text, required this.actions});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              for (final e in actions.entries)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: FilledButton(onPressed: () => e.value(), child: Text(e.key))),
            ]),
          ),
        ),
      );
}
