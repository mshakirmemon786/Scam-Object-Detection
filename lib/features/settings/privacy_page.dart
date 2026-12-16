import 'package:flutter/material.dart';

import '../../core/widgets/app_page.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

/// In-app privacy policy. NOTE: Google Play also needs this text hosted at a
/// public URL; have it reviewed before publishing.
class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});

  static const _sections = <(String, String)>[
    (
      'What stays on your phone',
      'Object detection runs entirely on your device. Camera frames and the photos you pick are processed in memory and are not uploaded, shared or stored by Scaim. The only thing written to storage is a temporary copy of a picked photo, used to show the result.'
    ),
    (
      'Your account',
      'When you create an account we store your name, email address and a sign-in record with Firebase Authentication (Google). If you sign in with Google, Google shares your name and email with us. Passwords are handled by Firebase and are never visible to the app.'
    ),
    (
      'Permissions',
      'Camera: to show the live preview and detect objects. Internet: to sign in and to send password reset emails. Photos: only the single image you choose through the system picker.'
    ),
    (
      'Deleting your data',
      'You can delete your account at any time in Settings > Delete account. This removes your sign-in record from Firebase Authentication.'
    ),
    (
      'Third parties',
      'Firebase Authentication and Google Sign-In (Google LLC) process sign-in data under their own privacy policies. We do not sell data and we do not show ads.'
    ),
    (
      'Changes and contact',
      'If this policy changes, the updated version will appear here. For questions, contact the app publisher through the store listing.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy policy')),
      body: AppPage(
        maxWidth: 640,
        padding: const EdgeInsets.fromLTRB(
            AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Last updated: December 2026',
                style: context.text.bodySmall),
            const SizedBox(height: AppSpace.l),
            for (final (title, body) in _sections) ...[
              Semantics(
                header: true,
                child: Text(title, style: context.text.titleMedium),
              ),
              const SizedBox(height: AppSpace.s),
              Text(body,
                  style: context.text.bodyLarge
                      ?.copyWith(color: context.appColors.muted)),
              const SizedBox(height: AppSpace.l),
            ],
          ],
        ),
      ),
    );
  }
}
