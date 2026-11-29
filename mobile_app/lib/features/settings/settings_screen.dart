import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/navigation/app_routes.dart';
import '../../core/services/api_service.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/notification_preferences_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/theme_controller.dart';
import '../dashboard/widgets/dashboard_sidebar.dart';
import '../dashboard/widgets/dashboard_page_heading.dart';
import '../../widgets/mobile_app_navigation.dart';
import '../../widgets/account_menu_button.dart';

Color get _settingsBackground => AppColors.pageBackground;
const _settingsAccent = Color(0xFF635BFF);
Color get _settingsBorder => AppColors.border;
Color get _settingsMuted => AppColors.muted;
const _settingsRed = Color(0xFFEF4444);

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.onNavigate,
    this.authService,
    this.notificationPreferencesService,
    super.key,
  });

  final ValueChanged<String> onNavigate;
  final AuthService? authService;
  final NotificationPreferencesService? notificationPreferencesService;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final ApiService? _apiService =
      widget.authService == null ? ApiService() : null;
  late final ApiService? _ownedNotificationApiService =
      widget.authService != null && widget.notificationPreferencesService == null
      ? ApiService()
      : null;
  late final AuthService? _ownedAuthService = widget.authService == null
      ? AuthService(apiService: _apiService)
      : null;
  late final AuthService _authService =
      widget.authService ?? _ownedAuthService!;
  late final _notificationPreferencesService =
      widget.notificationPreferencesService ??
      NotificationPreferencesService(
        apiService: _apiService ?? _ownedNotificationApiService!,
        authService: _authService,
      );
  static const _sections = [
    _SettingsSection('Profile', Icons.person_rounded),
    _SettingsSection('Security', Icons.shield_outlined),
    _SettingsSection('Notifications', Icons.notifications_rounded),
    _SettingsSection('API Keys', Icons.key_rounded),
  ];

  final _securityFormKey = GlobalKey<FormState>();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  String _selectedSection = 'Profile';
  AuthUser? _user;
  bool _isLoadingProfile = true;
  bool _isChangingPassword = false;
  bool _showCurrentPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  bool _isLoggingOut = false;
  NotificationPreferences? _notificationPreferences;
  bool _isLoadingNotificationPreferences = true;
  bool _isSavingNotificationPreferences = false;
  String? _notificationPreferencesError;

  @override
  void initState() {
    super.initState();
    unawaited(_loadProfile());
  }

  @override
  void dispose() {
    _ownedAuthService?.close();
    _ownedNotificationApiService?.close();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    try {
      final user = await _authService.validateSession();
      if (!mounted) return;
      if (user == null) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
        return;
      }
      setState(() => _user = user);
      unawaited(_loadNotificationPreferences());
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
      } else {
        setState(() {
          _notificationPreferencesError = error.message;
          _isLoadingNotificationPreferences = false;
        });
        _showMessage(error.message);
      }
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _loadNotificationPreferences() async {
    setState(() {
      _isLoadingNotificationPreferences = true;
      _notificationPreferencesError = null;
    });
    try {
      final preferences = await _notificationPreferencesService.fetch();
      if (mounted) setState(() => _notificationPreferences = preferences);
    } on NotificationPreferencesServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
      } else {
        setState(() => _notificationPreferencesError = error.message);
      }
    } finally {
      if (mounted) setState(() => _isLoadingNotificationPreferences = false);
    }
  }

  Future<void> _saveNotificationPreferences({
    bool? securityAlertsEnabled,
    bool? weeklyReportEnabled,
  }) async {
    final current = _notificationPreferences;
    if (current == null || _isSavingNotificationPreferences) return;

    setState(() => _isSavingNotificationPreferences = true);
    try {
      final preferences = await _notificationPreferencesService.update(
        NotificationPreferences(
          securityAlertsEnabled:
              securityAlertsEnabled ?? current.securityAlertsEnabled,
          weeklyReportEnabled:
              weeklyReportEnabled ?? current.weeklyReportEnabled,
        ),
      );
      if (!mounted) return;
      setState(() => _notificationPreferences = preferences);
      _showMessage('Notification preferences saved.');
    } on NotificationPreferencesServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
      } else {
        _showMessage(error.message);
      }
    } finally {
      if (mounted) setState(() => _isSavingNotificationPreferences = false);
    }
  }

  void _handleNavigation(String section) {
    if (section != 'Settings') widget.onNavigate(section);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmLogout() async {
    if (_isLoggingOut) return;
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You will return to the ZeroPhish AI home page.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _settingsRed),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await _authService.logout();
      if (!mounted) return;
      Navigator.of(context)
          .pushNamedAndRemoveUntil<void>(AppRoutes.home, (_) => false);
    } on AuthServiceException catch (error) {
      if (mounted) _showMessage(error.message);
    } finally {
      if (mounted) setState(() => _isLoggingOut = false);
    }
  }

  String? _validateCurrentPassword(String? value) {
    if (value == null || value.isEmpty) return 'Enter your current password';
    return null;
  }

  String? _validateNewPassword(String? value) {
    if (value == null || value.length < 8) {
      return 'Use at least 8 characters';
    }
    if (value.length > 72) {
      return 'Use a password of no more than 72 characters';
    }
    return null;
  }

  String? _validateConfirmPassword(String? value) {
    if (value != _newPasswordController.text) {
      return 'Passwords do not match';
    }
    return null;
  }

  Future<void> _updatePassword() async {
    if (_isChangingPassword || !_securityFormKey.currentState!.validate()) {
      return;
    }

    setState(() => _isChangingPassword = true);
    try {
      await _authService.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      _securityFormKey.currentState?.reset();
      _showMessage('Password updated successfully.');
    } on AuthServiceException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        Navigator.of(context).pushNamedAndRemoveUntil<void>(
          AppRoutes.login,
          (route) => route.settings.name == AppRoutes.home,
        );
      } else {
        _showMessage(error.message);
      }
    } finally {
      if (mounted) setState(() => _isChangingPassword = false);
    }
  }

  Future<void> _setDarkMode(bool value) async {
    try {
      await ThemeControllerScope.of(context).setDarkMode(value);
    } on ThemePreferenceException catch (error) {
      if (mounted) _showMessage(error.message);
    } on PlatformException {
      if (mounted) _showMessage('Could not save the appearance preference.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1000) {
          return _buildWideLayout(context);
        }
        return _buildMobileLayout(context);
      },
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: _settingsBackground,
      body: Row(
        children: [
          SizedBox(
            width: 250,
            child: DashboardSidebar(
              isDrawer: false,
              selectedSection: 'Settings',
              onSelected: _handleNavigation,
            ),
          ),
          Expanded(
            child: Column(
              children: [
                const _SettingsHeader(isWide: true),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 220,
                          child: _buildSectionNavigation(isWide: true),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: SingleChildScrollView(
                            child: _buildSettingsPanel(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return Scaffold(
      backgroundColor: _settingsBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.navyBlue,
        elevation: 0,
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: 'Open navigation menu',
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(Icons.menu_rounded),
          ),
        ),
        title: const DashboardBrand(compact: true),
        titleSpacing: 0,
        actions: [
          IconButton(
            tooltip: 'Notifications',
            onPressed: () => _showMessage('No new notifications.'),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
          AccountMenuButton(
            onOpenSettings: () => setState(() => _selectedSection = 'Profile'),
          ),
        ],
      ),
      drawer: Drawer(
        child: SafeArea(
          child: DashboardSidebar(
            isDrawer: true,
            selectedSection: 'Settings',
            onSelected: _handleNavigation,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _SettingsHeader(),
            const SizedBox(height: 16),
            _buildSectionNavigation(isWide: false),
            const SizedBox(height: 14),
            _buildSettingsPanel(context),
          ],
        ),
      ),
      bottomNavigationBar: MobileAppNavigation(
        selectedSection: 'Settings',
        onSelected: _handleNavigation,
      ),
    );
  }

  Widget _buildSectionNavigation({required bool isWide}) {
    if (!isWide) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final section in _sections) ...[
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(
                    section.icon,
                    size: 17,
                    color: _selectedSection == section.label
                        ? _settingsAccent
                        : _settingsMuted,
                  ),
                  label: Text(section.label),
                  selected: _selectedSection == section.label,
                  onSelected: (_) =>
                      setState(() => _selectedSection = section.label),
                  selectedColor: AppColors.selectedSurface,
                  side: BorderSide(
                    color: _selectedSection == section.label
                        ? AppColors.selectedSurface
                        : _settingsBorder,
                  ),
                  labelStyle: TextStyle(
                    color: _selectedSection == section.label
                        ? _settingsAccent
                        : AppColors.navyBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: _settingsCardDecoration,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final section in _sections)
            ListTile(
              selected: _selectedSection == section.label,
              selectedTileColor: AppColors.selectedSurface,
              leading: Icon(section.icon, size: 20),
              title: Text(section.label),
              dense: true,
              onTap: () => setState(() => _selectedSection = section.label),
            ),
        ],
      ),
    );
  }

  Widget _buildSettingsPanel(BuildContext context) {
    final content = switch (_selectedSection) {
      'Security' => _buildSecurityContent(context),
      'Notifications' => _buildNotificationsContent(context),
      'API Keys' => _buildApiKeysContent(context),
      _ => _buildProfileContent(context),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: _settingsCardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _settingsPanelTitle,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.navyBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Divider(height: 1, color: _settingsBorder),
          const SizedBox(height: 20),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 690),
            child: content,
          ),
        ],
      ),
    );
  }

  String get _settingsPanelTitle {
    switch (_selectedSection) {
      case 'Security':
        return 'Security Settings';
      case 'Notifications':
        return 'Notification Preferences';
      case 'API Keys':
        return 'API Configuration';
      default:
        return 'Profile Details';
    }
  }

  Widget _buildProfileContent(BuildContext context) {
    if (_isLoadingProfile) {
      return const Center(child: CircularProgressIndicator());
    }

    final user = _user;
    if (user == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Account information is unavailable.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadProfile,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsSectionHeading(title: 'Account details'),
        const SizedBox(height: 14),
        _SettingsProfileValue(
          label: 'Full name',
          value: user.fullName,
          icon: Icons.person_outline_rounded,
        ),
        const SizedBox(height: 12),
        _SettingsProfileValue(
          label: 'Email address',
          value: user.email,
          icon: Icons.email_outlined,
        ),
        const SizedBox(height: 12),
        _SettingsProfileValue(
          label: 'Account ID',
          value: user.id.toString(),
          icon: Icons.fingerprint_rounded,
        ),
        const SizedBox(height: 12),
        _SettingsProfileValue(
          label: 'Current plan',
          value: user.subscriptionPlan,
          icon: Icons.workspace_premium_outlined,
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => widget.onNavigate('Upgrade Plan'),
            icon: const Icon(Icons.compare_arrows_rounded, size: 18),
            label: const Text('Compare plans'),
          ),
        ),
        const SizedBox(height: 24),
        _SettingsSectionHeading(title: 'Appearance'),
        const SizedBox(height: 14),
        _SettingsToggleTile(
          title: 'Dark Mode',
          subtitle: 'Use a dark color scheme throughout the app.',
          value: ThemeControllerScope.of(context).isDarkMode,
          onChanged: _setDarkMode,
        ),
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: _isLoggingOut ? null : _confirmLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(_isLoggingOut ? 'Logging out...' : 'Log out'),
            style: OutlinedButton.styleFrom(
              foregroundColor: _settingsRed,
              side: BorderSide(color: _settingsBorder),
              minimumSize: const Size(120, 44),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecurityContent(BuildContext context) {
    return Form(
      key: _securityFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SettingsFieldLabel(label: 'Current Password'),
          _buildPasswordField(
            controller: _currentPasswordController,
            validator: _validateCurrentPassword,
            visible: _showCurrentPassword,
            onToggleVisibility: () =>
                setState(() => _showCurrentPassword = !_showCurrentPassword),
          ),
          const SizedBox(height: 18),
          _SettingsFieldLabel(label: 'New Password'),
          _buildPasswordField(
            controller: _newPasswordController,
            validator: _validateNewPassword,
            visible: _showNewPassword,
            onToggleVisibility: () =>
                setState(() => _showNewPassword = !_showNewPassword),
          ),
          const SizedBox(height: 18),
          _SettingsFieldLabel(label: 'Confirm New Password'),
          _buildPasswordField(
            controller: _confirmPasswordController,
            validator: _validateConfirmPassword,
            visible: _showConfirmPassword,
            onToggleVisibility: () =>
                setState(() => _showConfirmPassword = !_showConfirmPassword),
          ),
          const SizedBox(height: 22),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              onPressed: _isChangingPassword ? null : _updatePassword,
              style: FilledButton.styleFrom(
                backgroundColor: _settingsAccent,
                foregroundColor: AppColors.white,
                minimumSize: const Size(160, 44),
              ),
              child: _isChangingPassword
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.white,
                      ),
                    )
                  : const Text('Update Password'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsContent(BuildContext context) {
    if (_isLoadingNotificationPreferences) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_notificationPreferencesError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _notificationPreferencesError!,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _loadNotificationPreferences,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      );
    }

    final preferences = _notificationPreferences;
    if (preferences == null) {
      return const _UnavailableSettingsNote(
        message: 'Notification preferences could not be loaded.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SettingsToggleTile(
          title: 'Security Alerts',
          subtitle: 'Show saved high-risk scan alerts in the dashboard.',
          value: preferences.securityAlertsEnabled,
          onChanged: _isSavingNotificationPreferences
              ? null
              : (value) => _saveNotificationPreferences(
                  securityAlertsEnabled: value,
                ),
        ),
        const SizedBox(height: 12),
        _SettingsToggleTile(
          title: 'Weekly Reports',
          subtitle:
              'Save your preference for weekly summaries. Scheduled delivery '
              'is not configured.',
          value: preferences.weeklyReportEnabled,
          onChanged: _isSavingNotificationPreferences
              ? null
              : (value) =>
                  _saveNotificationPreferences(weeklyReportEnabled: value),
        ),
        if (_isSavingNotificationPreferences) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(minHeight: 2),
        ],
      ],
    );
  }

  Widget _buildApiKeysContent(BuildContext context) {
    return const _UnavailableSettingsNote(
      message: 'API key management is not supported by the current backend.',
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required String? Function(String?) validator,
    required bool visible,
    required VoidCallback onToggleVisibility,
  }) {
    return TextFormField(
      controller: controller,
      validator: validator,
      obscureText: !visible,
      textInputAction: TextInputAction.next,
      decoration: _settingsInputDecoration('Enter password').copyWith(
        suffixIcon: IconButton(
          tooltip: visible ? 'Hide password' : 'Show password',
          onPressed: onToggleVisibility,
          icon: Icon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
        ),
      ),
    );
  }

  InputDecoration _settingsInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(7),
        borderSide: BorderSide(color: _settingsBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(7),
        borderSide: BorderSide(color: _settingsBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(7),
        borderSide: const BorderSide(color: _settingsAccent, width: 1.4),
      ),
    );
  }
}

class _SettingsHeader extends StatelessWidget {
  const _SettingsHeader({this.isWide = false});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    return DashboardPageHeading(
      title: 'Settings',
      subtitle: 'Manage your account details, security, and appearance.',
      isWide: isWide,
    );
  }
}

class _SettingsFieldLabel extends StatelessWidget {
  const _SettingsFieldLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.navyBlue, fontWeight: FontWeight.w500),
      ),
    );
  }
}

class _SettingsSectionHeading extends StatelessWidget {
  const _SettingsSectionHeading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
            color: AppColors.navyBlue,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Divider(height: 1, color: _settingsBorder),
      ],
    );
  }
}

class _SettingsProfileValue extends StatelessWidget {
  const _SettingsProfileValue({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        border: Border.all(color: _settingsBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(icon, color: _settingsAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.labelMedium?.copyWith(color: _settingsMuted),
                ),
                const SizedBox(height: 3),
                SelectableText(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UnavailableSettingsNote extends StatelessWidget {
  const _UnavailableSettingsNote({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.subtleSurface,
        border: Border.all(color: _settingsBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: AppColors.navyBlue),
      ),
    );
  }
}

class _SettingsToggleTile extends StatelessWidget {
  const _SettingsToggleTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: _settingsBorder),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.navyBlue,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: textTheme.bodySmall?.copyWith(
                    color: _settingsMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: _settingsAccent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SettingsSection {
  const _SettingsSection(this.label, this.icon);

  final String label;
  final IconData icon;
}

BoxDecoration get _settingsCardDecoration => BoxDecoration(
  color: AppColors.surface,
  border: Border.all(color: _settingsBorder),
  borderRadius: BorderRadius.circular(9),
);
