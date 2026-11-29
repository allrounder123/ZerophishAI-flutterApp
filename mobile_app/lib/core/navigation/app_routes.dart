class AppRoutes {
  const AppRoutes._();

  static const home = '/';
  static const signup = '/signup';
  static const login = '/login';
  static const dashboard = '/dashboard';
  static const emailScan = '/dashboard/email-scan';
  static const urlScanner = '/dashboard/url-scanner';
  static const scanHistory = '/dashboard/history';
  static const threatIntelligence = '/dashboard/threat-intelligence';
  static const reports = '/dashboard/reports';
  static const settings = '/dashboard/settings';
  static const upgradePlan = '/dashboard/upgrade-plan';

  static String? dashboardRouteForSection(String section) {
    switch (section) {
      case 'Dashboard':
        return dashboard;
      case 'Email Scan':
        return emailScan;
      case 'URL Scanner':
        return urlScanner;
      case 'Scan History':
        return scanHistory;
      case 'Threat Intelligence':
        return threatIntelligence;
      case 'Reports':
        return reports;
      case 'Settings':
        return settings;
      case 'Upgrade Plan':
        return upgradePlan;
      default:
        return null;
    }
  }
}
