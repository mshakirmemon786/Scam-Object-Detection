import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/app_scope.dart';
import '../../core/widgets/app_page.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/brand_mark.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../auth/auth_repository.dart';
import '../camera/camera_page.dart';
import '../gallery/gallery_result_page.dart';
import '../settings/settings_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  Future<void> _pickFromGallery(BuildContext context) async {
    final navigator = Navigator.of(context);
    try {
      final picked =
          await ImagePicker().pickImage(source: ImageSource.gallery);
      if (picked == null) return; // cancelled: nothing to do
      await navigator.push(MaterialPageRoute(
          builder: (_) => GalleryResultPage(sourcePath: picked.path)));
    } catch (_) {
      if (context.mounted) {
        AppSnackbar.show(
            context, 'Could not open your gallery. Please try again.',
            error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AppScope.of(context).auth;
    return Scaffold(
      body: AppPage(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.l, AppSpace.m, AppSpace.l, AppSpace.l),
        child: StreamBuilder<AppUser?>(
          stream: auth.authStateChanges(),
          initialData: auth.currentUser,
          builder: (context, snap) {
            final user = snap.data;
            final first = (user?.displayName ?? '').trim().split(' ').first;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 40),
                    const SizedBox(width: AppSpace.s + 4),
                    Text('Scaim', style: context.text.titleLarge),
                    const Spacer(),
                    IconButton.filledTonal(
                      tooltip: 'Settings',
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => const SettingsPage())),
                      icon: const Icon(Icons.settings_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.xl),
                Semantics(
                  header: true,
                  child: Text(
                    first.isEmpty ? 'Ready to scan?' : 'Hi, $first',
                    style: context.text.displaySmall,
                  ),
                ),
                const SizedBox(height: AppSpace.s),
                Text(
                  'What would you like to identify?',
                  style: context.text.bodyLarge
                      ?.copyWith(color: context.appColors.muted),
                ),
                const SizedBox(height: AppSpace.xl),
                _ActionCard(
                  primary: true,
                  icon: Icons.photo_camera_rounded,
                  title: 'Scan with camera',
                  subtitle: 'Point at anything and see what Scaim finds, live.',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const CameraPage())),
                ),
                const SizedBox(height: AppSpace.m),
                _ActionCard(
                  icon: Icons.photo_library_rounded,
                  title: 'Choose from gallery',
                  subtitle: 'Pick a photo and find every object in it.',
                  onTap: () => _pickFromGallery(context),
                ),
                const SizedBox(height: AppSpace.xl),
                Row(
                  children: [
                    Icon(Icons.lock_outline_rounded,
                        size: 18, color: context.appColors.muted),
                    const SizedBox(width: AppSpace.s),
                    Expanded(
                      child: Text(
                        'Everything is detected on your phone. Photos are never uploaded.',
                        style: context.text.bodySmall,
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.primary = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    final bg = primary ? scheme.primary : scheme.surface;
    final fg = primary ? scheme.onPrimary : scheme.onSurface;
    final sub = primary
        ? scheme.onPrimary.withValues(alpha: 0.85)
        : context.appColors.muted;
    return Semantics(
      button: true,
      label: '$title. $subtitle',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardBr,
          side: primary
              ? BorderSide.none
              : BorderSide(color: scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: primary
                            ? scheme.onPrimary.withValues(alpha: 0.16)
                            : scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      child: Icon(icon,
                          size: 28,
                          color: primary ? scheme.onPrimary : scheme.primary),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_forward_rounded, color: fg),
                  ],
                ),
                const SizedBox(height: AppSpace.l),
                Text(title,
                    style: context.text.headlineSmall?.copyWith(color: fg)),
                const SizedBox(height: AppSpace.xs),
                Text(subtitle,
                    style: context.text.bodyMedium?.copyWith(color: sub)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
