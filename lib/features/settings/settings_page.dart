import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/app_scope.dart';
import '../../app/navigation.dart';
import '../../core/widgets/app_bottom_sheet.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/app_text_field.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_tokens.dart';
import '../auth/auth_repository.dart';
import '../auth/auth_widgets.dart';
import 'about_page.dart';
import 'advanced_page.dart';
import 'privacy_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
                AppSpace.m, AppSpace.s, AppSpace.m, AppSpace.xl),
            children: [
              StreamBuilder<AppUser?>(
                stream: s.auth.authStateChanges(),
                initialData: s.auth.currentUser,
                builder: (context, snap) => _ProfileCard(user: snap.data),
              ),
              const _SectionLabel('Appearance'),
              const _ThemeSelector(),
              const _SectionLabel('General'),
              _Group(children: [
                _Tile(
                  icon: Icons.tune_rounded,
                  title: 'Advanced',
                  subtitle: 'Detection model',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const AdvancedPage())),
                ),
                _Tile(
                  icon: Icons.privacy_tip_outlined,
                  title: 'Privacy policy',
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const PrivacyPage())),
                ),
                _Tile(
                  icon: Icons.share_rounded,
                  title: 'Share Scaim',
                  onTap: () => SharePlus.instance.share(ShareParams(
                    text:
                        'I use Scaim to identify objects with my camera. Check it out!',
                  )),
                ),
                _Tile(
                  icon: Icons.info_outline_rounded,
                  title: 'About',
                  onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const AboutPage())),
                ),
              ]),
              const _SectionLabel('Account'),
              _Group(children: [
                _Tile(
                  icon: Icons.logout_rounded,
                  title: 'Log out',
                  onTap: () => _logout(context),
                ),
                _Tile(
                  icon: Icons.delete_outline_rounded,
                  title: 'Delete account',
                  subtitle: 'Permanently remove your account',
                  destructive: true,
                  onTap: () => _confirmDelete(context),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _logout(BuildContext context) async {
    final auth = AppScope.of(context).auth;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will need to log in again to keep scanning.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Log out')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    popToRoot(context);
    await auth.signOut();
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
            'This permanently deletes your account and cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(
                foregroundColor: Theme.of(ctx).colorScheme.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _deleteWithReauth(context);
  }

  Future<void> _deleteWithReauth(BuildContext context) async {
    final auth = AppScope.of(context).auth;
    try {
      await auth.deleteAccount();
      if (context.mounted) popToRoot(context);
    } on AuthFailure catch (e) {
      if (!context.mounted) return;
      if (e.needsRecentLogin) {
        final done = await showAppBottomSheet<bool>(
          context: context,
          builder: (_) => _ReauthSheet(user: auth.currentUser),
        );
        if (done == true && context.mounted) {
          await _deleteWithReauth(context);
        }
      } else {
        AppSnackbar.show(context, e.message, error: true);
      }
    }
  }
}

class _ReauthSheet extends StatefulWidget {
  const _ReauthSheet({required this.user});
  final AppUser? user;

  @override
  State<_ReauthSheet> createState() => _ReauthSheetState();
}

class _ReauthSheetState extends State<_ReauthSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    final auth = AppScope.of(context).auth;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (widget.user?.usesPassword ?? true) {
        await auth.reauthenticateWithPassword(_password.text);
      } else {
        await auth.reauthenticateWithGoogle();
      }
      if (mounted) Navigator.pop(context, true);
    } on AuthFailure catch (e) {
      if (mounted && !e.cancelled) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final usesPassword = widget.user?.usesPassword ?? true;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Confirm it is you', style: context.text.titleLarge),
        const SizedBox(height: AppSpace.s),
        Text(
          usesPassword
              ? 'For your security, enter your password to delete your account.'
              : 'For your security, sign in with Google again to delete your account.',
          style: context.text.bodyMedium
              ?.copyWith(color: context.appColors.muted),
        ),
        const SizedBox(height: AppSpace.m),
        if (usesPassword)
          AppTextField(
            controller: _password,
            label: 'Password',
            icon: Icons.lock_outline_rounded,
            obscure: true,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _confirm(),
          ),
        if (_error != null) ...[
          const SizedBox(height: AppSpace.m),
          ErrorBanner(message: _error!),
        ],
        const SizedBox(height: AppSpace.m),
        AppButton(
          label: usesPassword ? 'Confirm' : 'Continue with Google',
          loading: _busy,
          onPressed: _busy ? null : _confirm,
        ),
        const SizedBox(height: AppSpace.s),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user});
  final AppUser? user;

  @override
  Widget build(BuildContext context) {
    final name = user?.nameOrEmail ?? 'Account';
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return AppCard(
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: context.scheme.primaryContainer,
            child: Text(initial,
                style: context.text.titleLarge
                    ?.copyWith(color: context.scheme.primary)),
          ),
          const SizedBox(width: AppSpace.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleMedium),
                if (user?.email != null)
                  Text(user!.email!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium
                          ?.copyWith(color: context.appColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpace.xs, AppSpace.l, AppSpace.xs, AppSpace.s),
        child: Semantics(
          header: true,
          child: Text(text.toUpperCase(),
              style: context.text.labelMedium
                  ?.copyWith(color: context.appColors.muted)),
        ),
      );
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.cardBr,
        side: BorderSide(color: context.scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(indent: 56),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.icon,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? context.scheme.error : null;
    return ListTile(
      minTileHeight: 56,
      leading: Icon(icon, color: color),
      title: Text(title, style: TextStyle(color: color)),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: destructive
          ? null
          : Icon(Icons.chevron_right_rounded, color: context.appColors.muted),
      onTap: onTap,
    );
  }
}

class _ThemeSelector extends StatelessWidget {
  const _ThemeSelector();

  @override
  Widget build(BuildContext context) {
    final theme = AppScope.of(context).theme;
    return ListenableBuilder(
      listenable: theme,
      builder: (context, _) => SizedBox(
        width: double.infinity,
        child: SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          style: SegmentedButton.styleFrom(
              minimumSize: const Size.fromHeight(48)),
          segments: const [
            ButtonSegment(
                value: ThemeMode.system,
                icon: Icon(Icons.brightness_auto_rounded),
                label: Text('System')),
            ButtonSegment(
                value: ThemeMode.light,
                icon: Icon(Icons.light_mode_rounded),
                label: Text('Light')),
            ButtonSegment(
                value: ThemeMode.dark,
                icon: Icon(Icons.dark_mode_rounded),
                label: Text('Dark')),
          ],
          selected: {theme.mode},
          onSelectionChanged: (s) => theme.setMode(s.first),
        ),
      ),
    );
  }
}
