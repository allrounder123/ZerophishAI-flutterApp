import 'package:flutter/material.dart';

import '../core/navigation/app_routes.dart';
import '../core/services/auth_service.dart';
import '../core/theme/app_colors.dart';

class AccountMenuButton extends StatefulWidget {
  const AccountMenuButton({
    required this.onOpenSettings,
    this.authService,
    this.radius = 17,
    super.key,
  });

  final VoidCallback onOpenSettings;
  final AuthService? authService;
  final double radius;

  @override
  State<AccountMenuButton> createState() => _AccountMenuButtonState();
}

class _AccountMenuButtonState extends State<AccountMenuButton> {
  late final _authService = widget.authService ?? AuthService();
  late final _ownsAuthService = widget.authService == null;
  AuthUser? _user;
  bool _isLoading = false;

  @override
  void dispose() {
    if (_ownsAuthService) _authService.close();
    super.dispose();
  }

  Future<void> _openMenu() async {
    if (_isLoading) return;
    setState(() => _isLoading = true);

    try {
      final user = await _authService.validateSession();
      if (!mounted) return;
      if (user == null) {
        _showMessage('Your session has expired. Please sign in again.');
        await _goToLogin();
        return;
      }

      setState(() {
        _user = user;
        _isLoading = false;
      });
      final action = await _showMenu(user);
      if (!mounted || action == null) return;

      switch (action) {
        case _AccountMenuAction.account:
          await _showAccountDetails(user);
        case _AccountMenuAction.settings:
          widget.onOpenSettings();
        case _AccountMenuAction.switchAccount:
          await _signOut(switchAccount: true);
        case _AccountMenuAction.logout:
          await _signOut(switchAccount: false);
      }
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<_AccountMenuAction?> _showMenu(AuthUser user) {
    final button = context.findRenderObject();
    final overlay = Overlay.of(context).context.findRenderObject();
    if (button is! RenderBox || overlay is! RenderBox) {
      return Future.value(null);
    }

    final topLeft = button.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = button.localToGlobal(
      button.size.bottomRight(Offset.zero),
      ancestor: overlay,
    );
    final position = RelativeRect.fromRect(
      Rect.fromPoints(topLeft, bottomRight),
      Offset.zero & overlay.size,
    );

    return showMenu<_AccountMenuAction>(
      context: context,
      position: position,
      items: [
        PopupMenuItem<_AccountMenuAction>(
          enabled: false,
          child: SizedBox(
            width: 230,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  user.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: _AccountMenuAction.account,
          child: _AccountMenuLabel(
            icon: Icons.account_circle_outlined,
            label: 'Account information',
          ),
        ),
        const PopupMenuItem(
          value: _AccountMenuAction.settings,
          child: _AccountMenuLabel(
            icon: Icons.settings_outlined,
            label: 'Settings',
          ),
        ),
        const PopupMenuItem(
          value: _AccountMenuAction.switchAccount,
          child: _AccountMenuLabel(
            icon: Icons.switch_account_outlined,
            label: 'Switch account',
          ),
        ),
        const PopupMenuItem(
          value: _AccountMenuAction.logout,
          child: _AccountMenuLabel(
            icon: Icons.logout_rounded,
            label: 'Log out',
          ),
        ),
      ],
    );
  }

  Future<void> _showAccountDetails(AuthUser user) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Account information'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _AccountDetail(label: 'Full name', value: user.fullName),
            const SizedBox(height: 14),
            _AccountDetail(label: 'Email', value: user.email),
            const SizedBox(height: 14),
            _AccountDetail(label: 'Account ID', value: user.id.toString()),
            const SizedBox(height: 14),
            _AccountDetail(label: 'Current plan', value: user.subscriptionPlan),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _signOut({required bool switchAccount}) async {
    final shouldContinue = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(switchAccount ? 'Switch account?' : 'Log out?'),
        content: Text(
          switchAccount
              ? 'You will sign out and return to the sign-in screen.'
              : 'You will sign out and return to the ZeroPhish AI home page.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(switchAccount ? 'Continue' : 'Log out'),
          ),
        ],
      ),
    );
    if (shouldContinue != true || !mounted) return;

    try {
      await _authService.logout();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil<void>(
        switchAccount ? '/login' : '/',
        (_) => false,
      );
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    }
  }

  Future<void> _goToLogin() async {
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil<void>(
      AppRoutes.login,
      (route) => route.settings.name == AppRoutes.home,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _initials(String fullName) {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '';
    if (parts.length == 1) return parts.first.characters.first.toUpperCase();
    return '${parts.first.characters.first}${parts.last.characters.first}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 14),
      child: Semantics(
        button: true,
        label: 'Account menu',
        child: InkWell(
          onTap: _openMenu,
          customBorder: const CircleBorder(),
          child: CircleAvatar(
            radius: widget.radius,
            backgroundColor: AppColors.electricBlue,
            child: _isLoading
                ? SizedBox(
                    width: widget.radius,
                    height: widget.radius,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.white,
                    ),
                  )
                : _user == null
                ? Icon(
                    Icons.person_outline_rounded,
                    size: widget.radius * 1.15,
                    color: AppColors.white,
                  )
                : Text(
                    _initials(_user!.fullName),
                    style: TextStyle(
                      color: AppColors.white,
                      fontSize: widget.radius * 0.72,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _AccountMenuLabel extends StatelessWidget {
  const _AccountMenuLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 19),
        const SizedBox(width: 12),
        Expanded(
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _AccountDetail extends StatelessWidget {
  const _AccountDetail({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: AppColors.muted),
        ),
        const SizedBox(height: 3),
        SelectableText(
          value,
          style: Theme.of(context).textTheme.bodyMedium
              ?.copyWith(color: AppColors.navyBlue),
        ),
      ],
    );
  }
}

enum _AccountMenuAction { account, settings, switchAccount, logout }
