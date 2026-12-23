import 'package:share_plus/share_plus.dart';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Saves and shares PDF/JSON reports on Android (and safe fallback on Web).
class ReportExportService {
  Future<String> saveAndShare({
    required Uint8List bytes,
    required String filename,
    required String mimeType,
  }) async {
    if (kIsWeb) {
      return 'Report ready ($filename, ${bytes.length} bytes). Use direct API download on Web.';
    }

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: mimeType)],
        text: 'AccessAudit Accessibility Report ($filename)',
      ),
    );
    return file.path;
  }
}
