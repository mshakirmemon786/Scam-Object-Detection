import 'package:flutter/material.dart';

import '../core/widgets/state_views.dart';
import '../features/auth/auth_repository.dart';
import '../features/auth/login_page.dart';
import '../features/home/home_page.dart';
import '../features/onboarding/onboarding_page.dart';
import '../theme/app_theme.dart';
import 'app_scope.dart';

class ScaimApp extends StatelessWidget {
  const ScaimApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: services,
      child: ListenableBuilder(
        listenable: services.theme,
        builder: (context, _) => MaterialApp(
          title: 'Scaim',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: services.theme.mode,
          home: const RootGate(),
        ),
      ),
    );
  }
}

/// Decides the first screen: onboarding (once) -> login or home.
class RootGate extends StatelessWidget {
  const RootGate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return ListenableBuilder(
      listenable: s.settings,
      builder: (context, _) {
        if (!s.settings.onboardingDone) return const OnboardingPage();
        return StreamBuilder<AppUser?>(
          stream: s.auth.authStateChanges(),
          initialData: s.auth.currentUser,
          builder: (context, snap) {
            final waiting = snap.connectionState == ConnectionState.waiting &&
                !snap.hasData;
            final Widget child;
            if (waiting) {
              child = const Scaffold(
                  key: ValueKey('loading'), body: LoadingState());
            } else if (snap.data != null) {
              child = const HomePage(key: ValueKey('home'));
            } else {
              child = const LoginPage(key: ValueKey('login'));
            }
            return child;
          },
        );
      },
    );
  }
}
