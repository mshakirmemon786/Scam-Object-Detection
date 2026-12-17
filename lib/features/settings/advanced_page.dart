import 'package:flutter/material.dart';

import '../../app/app_scope.dart';
import '../../detection/detector.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';

/// Model choice lives here, not on the home screen.
class AdvancedPage extends StatelessWidget {
  const AdvancedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Advanced')),
      body: ListenableBuilder(
        listenable: settings,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.s),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.m),
              child: Text(
                'Detection model for the camera and the gallery. Box models: EfficientDet-Lite2 (default), Fast mode (SSD) and Tiny YOLOv2.',
                style: context.text.bodyMedium
                    ?.copyWith(color: context.appColors.muted),
              ),
            ),
            RadioGroup<ModelKind>(
              groupValue: settings.model,
              onChanged: (m) {
                if (m != null) settings.setModel(m);
              },
              child: Column(
                children: [
                  for (final m in ModelKind.values)
                    RadioListTile<ModelKind>(
                      value: m,
                      title: Text(m.title),
                      subtitle: Text(m.description),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.m, vertical: AppSpace.xs),
                    ),
                ],
              ),
            ),
            const Divider(height: AppSpace.xl),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                  AppSpace.l, AppSpace.s, AppSpace.l, AppSpace.xs),
              child: Text('Speed test',
                  style: context.text.titleSmall
                      ?.copyWith(color: context.appColors.muted)),
            ),
            SwitchListTile(
              title: const Text('Show detection speed'),
              subtitle: const Text(
                  'Shows milliseconds per detection on the camera screen.'),
              value: settings.showSpeed,
              onChanged: settings.setShowSpeed,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpace.m),
            ),
            ListTile(
              title: const Text('CPU threads'),
              subtitle: const Text('Try 2 and 4 and compare the speed.'),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpace.m),
              trailing: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 2, label: Text('2')),
                  ButtonSegment(value: 4, label: Text('4')),
                ],
                selected: {settings.threads},
                onSelectionChanged: (s) => settings.setThreads(s.first),
              ),
            ),
            SwitchListTile(
              title: const Text('Faster CPU kernels (XNNPACK)'),
              subtitle: const Text(
                  'Safe: if it cannot be used, the plain CPU is used instead. Applies the next time the camera opens.'),
              value: settings.xnnpack,
              onChanged: settings.setXnnpack,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: AppSpace.m),
            ),
          ],
        ),
      ),
    );
  }
}
