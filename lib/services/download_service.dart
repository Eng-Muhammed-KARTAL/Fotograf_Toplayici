import 'dart:typed_data';

// Conditional imports
import 'download_service_stub.dart'
    if (dart.library.io) 'download_service_native.dart'
    if (dart.library.html) 'download_service_web.dart' as impl;

class DownloadService {
  static Future<void> downloadFile(
    Uint8List bytes,
    String fileName,
    String folderName,
  ) async {
    await impl.downloadFile(bytes, fileName, folderName);
  }
}

