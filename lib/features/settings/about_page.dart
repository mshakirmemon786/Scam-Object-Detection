import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/brand_mark.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static const contactEmail = 'info@devnexhub.com';
  static const contactPhoneLabel = '+92 304 2513014';
  static const contactPhoneDial = '+923042513014';

  Future<void> _open(BuildContext context, Uri uri) async {
    var ok = false;
    try {
      ok = await launchUrl(uri);
    } catch (_) {}
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this on your device.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: AppPage(
        padding: const EdgeInsets.all(AppSpace.l),
        child: Column(
          children: [
            const SizedBox(height: AppSpace.l),
            const BrandMark(size: 88),
            const SizedBox(height: AppSpace.l),
            Text('Scaim', style: context.text.headlineMedium),
            const SizedBox(height: AppSpace.xs),
            FutureBuilder<PackageInfo>(
              future: PackageInfo.fromPlatform(),
              builder: (context, snap) => Text(
                snap.hasData
                    ? 'Version ${snap.data!.version} (${snap.data!.buildNumber})'
                    : 'Version',
                style: context.text.bodyMedium
                    ?.copyWith(color: context.appColors.muted),
              ),
            ),
            const SizedBox(height: AppSpace.l),
            Text(
              'Scaim identifies everyday objects with your camera or a photo from your gallery. Detection runs on your device using LiteRT (TensorFlow Lite) models.',
              textAlign: TextAlign.center,
              style: context.text.bodyLarge
                  ?.copyWith(color: context.appColors.muted),
            ),
            const SizedBox(height: AppSpace.l),
            Text('Developed by DevnexHub',
                style: context.text.titleMedium),
            const SizedBox(height: AppSpace.m),
            AppButton.outlined(
              key: const Key('contactEmail'),
              label: contactEmail,
              icon: Icons.email_outlined,
              onPressed: () => _open(context, Uri(scheme: 'mailto', path: contactEmail)),
            ),
            const SizedBox(height: AppSpace.s),
            AppButton.outlined(
              key: const Key('contactPhone'),
              label: contactPhoneLabel,
              icon: Icons.phone_outlined,
              onPressed: () => _open(context, Uri(scheme: 'tel', path: contactPhoneDial)),
            ),
            const SizedBox(height: AppSpace.xl),
            AppButton.outlined(
              label: 'Open-source licenses',
              icon: Icons.description_outlined,
              onPressed: () => showLicensePage(
                context: context,
                applicationName: 'Scaim',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
