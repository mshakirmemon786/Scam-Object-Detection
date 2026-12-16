import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

/// Original illustrations for onboarding, composed from shapes and icons.
class OnboardingIllustration extends StatelessWidget {
  const OnboardingIllustration({super.key, required this.page});

  final int page;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.primaryContainer.withValues(alpha: 0.55),
              ),
            ),
            FractionallySizedBox(
              widthFactor: 0.78,
              heightFactor: 0.78,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: scheme.primaryContainer,
                ),
              ),
            ),
            switch (page) {
              0 => const _CameraScene(),
              1 => const _GalleryScene(),
              _ => const _PrivacyScene(),
            },
          ],
        ),
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.width = 150, this.height = 200});

  final Widget child;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: scheme.outlineVariant, width: 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({required this.label, required this.width, required this.height});

  final String label;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final amber = context.appColors.detection;
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: amber, width: 3),
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: -20,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: amber,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: context.text.labelMedium
                    ?.copyWith(color: context.appColors.onDetection),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraScene extends StatelessWidget {
  const _CameraScene();

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return _Frame(
      child: Stack(
        children: [
          Positioned(
            left: 18,
            bottom: 24,
            child: Icon(Icons.local_cafe_rounded,
                size: 72, color: scheme.primary.withValues(alpha: 0.85)),
          ),
          const Positioned(
            left: 8,
            bottom: 14,
            child: _Box(label: 'cup 92%', width: 96, height: 96),
          ),
          Positioned(
            right: 14,
            top: 30,
            child: Icon(Icons.laptop_rounded,
                size: 44, color: scheme.outline.withValues(alpha: 0.6)),
          ),
          Positioned(
            bottom: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GalleryScene extends StatelessWidget {
  const _GalleryScene();

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: -0.12,
          child: _Frame(
            width: 140,
            height: 170,
            child: Container(color: scheme.surfaceContainerHigh),
          ),
        ),
        _Frame(
          width: 150,
          height: 180,
          child: Stack(
            children: [
              Positioned(
                left: 22,
                top: 56,
                child: Icon(Icons.pets_rounded,
                    size: 64, color: scheme.primary.withValues(alpha: 0.85)),
              ),
              const Positioned(
                left: 12,
                top: 48,
                child: _Box(label: 'dog 88%', width: 88, height: 88),
              ),
              Positioned(
                right: 14,
                bottom: 14,
                child: Icon(Icons.photo_library_rounded,
                    size: 28, color: scheme.outline),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PrivacyScene extends StatelessWidget {
  const _PrivacyScene();

  @override
  Widget build(BuildContext context) {
    final scheme = context.scheme;
    return Stack(
      alignment: Alignment.center,
      children: [
        _Frame(
          width: 140,
          height: 180,
          child: Center(
            child: Icon(Icons.smartphone_rounded,
                size: 84, color: scheme.outline.withValues(alpha: 0.5)),
          ),
        ),
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: scheme.primary,
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.35),
                blurRadius: 24,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Icon(Icons.lock_rounded, size: 40, color: scheme.onPrimary),
        ),
      ],
    );
  }
}
