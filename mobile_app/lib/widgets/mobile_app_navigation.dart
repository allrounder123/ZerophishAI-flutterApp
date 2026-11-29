import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

class MobileAppNavigation extends StatelessWidget {
  const MobileAppNavigation({
    required this.selectedSection,
    required this.onSelected,
    super.key,
  });

  final String selectedSection;
  final ValueChanged<String> onSelected;

  static const _primarySections = [
    _NavigationItem('Dashboard', Icons.dashboard_outlined, 'Home'),
    _NavigationItem('URL Scanner', Icons.link_rounded, 'URL'),
    _NavigationItem('Email Scan', Icons.email_outlined, 'Email'),
    _NavigationItem('Scan History', Icons.history_rounded, 'History'),
  ];

  static const _moreSections = [
    _NavigationItem(
      'Threat Intelligence',
      Icons.gpp_good_outlined,
      'Threat Intelligence',
    ),
    _NavigationItem('Reports', Icons.assessment_outlined, 'Reports'),
    _NavigationItem('Settings', Icons.settings_outlined, 'Settings'),
  ];

  int get _selectedIndex {
    final index = _primarySections.indexWhere(
      (item) => item.section == selectedSection,
    );
    return index < 0 ? _primarySections.length : index;
  }

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: _selectedIndex,
      onDestinationSelected: (index) {
        if (index < _primarySections.length) {
          onSelected(_primarySections[index].section);
        } else {
          _showMoreMenu(context);
        }
      },
      destinations: [
        for (final item in _primarySections)
          NavigationDestination(icon: Icon(item.icon), label: item.label),
        NavigationDestination(
          icon: const Icon(Icons.more_horiz_rounded),
          label: 'More',
        ),
      ],
    );
  }

  Future<void> _showMoreMenu(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in _moreSections)
                ListTile(
                  leading: Icon(
                    item.icon,
                    color: selectedSection == item.section
                        ? AppColors.electricBlue
                        : AppColors.navyBlue,
                  ),
                  title: Text(item.label),
                  selected: selectedSection == item.section,
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    onSelected(item.section);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavigationItem {
  const _NavigationItem(this.section, this.icon, this.label);

  final String section;
  final IconData icon;
  final String label;
}
