import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Saves and shares PDF/JSON reports on Android
/// and provides a safe fallback on Web.
class ReportExportService {
Future<String> saveAndShare({
required Uint8List bytes,
required String filename,
required String mimeType,
}) async {
try {
// Web platform fallback
if (kIsWeb) {
return 'Report ready ($filename, ${bytes.length} bytes). '
'Use direct API download on Web.';
}

  // Get application documents directory
  final Directory dir =
      await getApplicationDocumentsDirectory();

  // Create report file
  final File file = File('${dir.path}/$filename');

  // Save report bytes
  await file.writeAsBytes(bytes, flush: true);

  // Share generated PDF/JSON report
  await Share.shareXFiles(
    [
      XFile(
        file.path,
        mimeType: mimeType,
      ),
    ],
    text: 'AccessAudit Accessibility Report ($filename)',
    subject: 'AccessAudit Accessibility Report',
  );

  // Return saved report location
  return file.path;
} catch (e) {
  debugPrint('Report export error: $e');
  rethrow;
}

}
}
