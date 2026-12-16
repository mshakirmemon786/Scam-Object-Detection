import 'package:flutter/material.dart';

import '../../theme/app_tokens.dart';

/// Page body wrapper: safe area, scroll, centered max width on large screens.
class AppPage extends StatelessWidget {
  const AppPage({
    super.key,
    required this.child,
    this.maxWidth = 480,
    this.padding = AppSpace.page,
    this.scroll = true,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;
  final bool scroll;

  @override
  Widget build(BuildContext context) {
    final body = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(padding: padding, child: child),
      ),
    );
    return SafeArea(
      child: scroll
          ? LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: c.maxHeight),
                  child: body,
                ),
              ),
            )
          : body,
    );
  }
}
