import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../core/widgets/app_button.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import 'onboarding_illustrations.dart';

class _Slide {
  const _Slide(this.title, this.body);
  final String title;
  final String body;
}

const _slides = [
  _Slide('Point. Scan. Know.',
      'Open the camera and Scaim names everyday objects in real time.'),
  _Slide('Pick any photo',
      'Choose an image from your gallery and see every object found, with how sure the app is.'),
  _Slide('Private by design',
      'Detection runs on your phone. Your photos never leave your device.'),
];

/// Three short pages, skippable, shown only once.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _controller = PageController();
  int _index = 0;

  bool get _last => _index == _slides.length - 1;

  Future<void> _finish() => AppScope.of(context).settings.completeOnboarding();

  void _next() {
    if (_last) {
      _finish();
    } else {
      _controller.nextPage(
        duration: AppMotion.of(context),
        curve: AppMotion.curve,
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpace.s),
                    child: AnimatedOpacity(
                      duration: AppMotion.of(context, AppMotion.fast),
                      opacity: _last ? 0 : 1,
                      child: AppButton.text(
                        label: 'Skip',
                        onPressed: _last ? null : _finish,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _slides.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (context, i) => _SlideView(
                      page: i,
                      slide: _slides[i],
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: AppMotion.of(context, AppMotion.fast),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: i == _index ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _index
                              ? context.scheme.primary
                              : context.scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpace.l),
                  child: AppButton(
                    label: _last ? 'Get started' : 'Next',
                    onPressed: _next,
                    icon: _last ? Icons.arrow_forward_rounded : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.page, required this.slide});

  final int page;
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final art = (c.maxHeight * 0.55).clamp(160.0, 320.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.l),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: art,
                  height: art,
                  child: OnboardingIllustration(page: page),
                ),
                const SizedBox(height: AppSpace.xl),
                Text(
                  slide.title,
                  textAlign: TextAlign.center,
                  style: context.text.headlineLarge,
                ),
                const SizedBox(height: AppSpace.m),
                Text(
                  slide.body,
                  textAlign: TextAlign.center,
                  style: context.text.bodyLarge
                      ?.copyWith(color: context.appColors.muted),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
