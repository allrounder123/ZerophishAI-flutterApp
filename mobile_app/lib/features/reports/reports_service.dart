import '../dashboard/dashboard_service.dart';
import '../history/scan_history_service.dart';

class ReportsService {
  const ReportsService({
    required this.dashboardService,
    required this.scanHistoryService,
  });

  final DashboardService dashboardService;
  final ScanHistoryService scanHistoryService;

  Future<DashboardStats> fetchStats() => dashboardService.fetchStats();

  Future<List<ScanHistoryRecord>> fetchScans({int limit = 500}) =>
      scanHistoryService.fetchHistory(limit: limit);

  static String buildCsv(List<ScanHistoryRecord> records) {
    const headers = [
      'ID',
      'Scan Type',
      'Result',
      'Risk Score',
      'Scanned At',
      'Content',
      'Details',
    ];
    final rows = [
      headers,
      for (final record in records)
        [
          record.id.toString(),
          record.scanType,
          record.result,
          record.riskScore.toString(),
          record.scannedAt,
          record.content,
          record.details ?? '',
        ],
    ];
    return '${rows.map((row) => row.map(_csvCell).join(',')).join('\r\n')}\r\n';
  }
}

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';
