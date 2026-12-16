import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/brand_mark.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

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
