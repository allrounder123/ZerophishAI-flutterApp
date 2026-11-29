import 'package:flutter_test/flutter_test.dart';
import 'package:zerophish_mobile/features/history/scan_history_service.dart';
import 'package:zerophish_mobile/features/reports/reports_service.dart';

void main() {
  test('CSV report preserves real scan fields and escapes quoted content', () {
    const record = ScanHistoryRecord(
      id: 19,
      content: 'Email says "verify now",\nthen redirects',
      scanType: 'Email',
      riskScore: 93,
      result: 'High Risk',
      details: 'Credential lure "urgent"',
      scannedAt: '2026-11-27T10:00:00Z',
    );

    final csv = ReportsService.buildCsv([record]);

    expect(
      csv,
      '"ID","Scan Type","Result","Risk Score","Scanned At","Content","Details"\r\n'
      '"19","Email","High Risk","93","2026-11-27T10:00:00Z",'
      '"Email says ""verify now"",\nthen redirects",'
      '"Credential lure ""urgent"""\r\n',
    );
  });
}
