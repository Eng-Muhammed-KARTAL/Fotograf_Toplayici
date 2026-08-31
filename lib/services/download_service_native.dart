import 'dart:io';
import 'dart:typed_data';
import 'package:path_provider/path_provider.dart';

Future<void> downloadFile(Uint8List bytes, String fileName, String folderName) async {
  final directory = await _getDownloadDirectory();
  final sanitizedFolderName = folderName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  final folderPath = '${directory.path}/$sanitizedFolderName';
  
  final folder = Directory(folderPath);
  if (!await folder.exists()) {
    await folder.create(recursive: true);
  }
  
  final filePath = '$folderPath/$fileName';
  final file = File(filePath);
  await file.writeAsBytes(bytes);
}

Future<Directory> _getDownloadDirectory() async {
  if (Platform.isAndroid) {
    final dir = Directory('/storage/emulated/0/Download/FotoToplayici');
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  } else if (Platform.isIOS) {
    return await getApplicationDocumentsDirectory();
  } else {
    // Windows, macOS, Linux
    final dir = await getDownloadsDirectory() ?? await getApplicationDocumentsDirectory();
    final appDir = Directory('${dir.path}/FotoToplayici');
    if (!await appDir.exists()) {
      await appDir.create(recursive: true);
    }
    return appDir;
  }
}

