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
                'Detection model for the camera. The gallery always uses a box model (SSD or YOLO).',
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
          ],
        ),
      ),
    );
  }
}
