import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'data_backup_service.dart';

const String _folderName = 'StockFlow';
const String _backupSubfolderName = 'Backups';
const String _backupFileName = 'stockflow_backup.json';
const String _driveFolderMimeType = 'application/vnd.google-apps.folder';

Future<String> _getOrCreateFolder(String accessToken, String folderName, [String? parentFolderId]) async {
  String searchQuery = "mimeType='$_driveFolderMimeType' and name='$folderName' and trashed=false";
  if (parentFolderId != null) {
    searchQuery += " and '$parentFolderId' in parents";
  }
  
  final searchUrl = Uri.https('www.googleapis.com', '/drive/v3/files', {
    'q': searchQuery,
    'fields': 'files(id,name)',
  });
  
  final searchResponse = await http.get(
    searchUrl,
    headers: {'Authorization': 'Bearer $accessToken'},
  );

  final searchData = jsonDecode(searchResponse.body) as Map<String, dynamic>;
  
  if (searchData['files'] != null && (searchData['files'] as List).isNotEmpty) {
    return searchData['files'][0]['id'] as String;
  }

  final createUrl = Uri.https('www.googleapis.com', '/drive/v3/files');
  final createBody = <String, dynamic>{
    'name': folderName,
    'mimeType': _driveFolderMimeType,
  };
  if (parentFolderId != null) {
    createBody['parents'] = [parentFolderId];
  }
  
  final createResponse = await http.post(
    createUrl,
    headers: {
      'Authorization': 'Bearer $accessToken',
      'Content-Type': 'application/json',
    },
    body: jsonEncode(createBody),
  );

  final createData = jsonDecode(createResponse.body) as Map<String, dynamic>;
  return createData['id'] as String;
}

Future<String?> _findBackupFile(String accessToken, String folderId) async {
  final searchUrl = Uri.https('www.googleapis.com', '/drive/v3/files', {
    'q': "'$folderId' in parents and name='$_backupFileName' and trashed=false",
    'fields': 'files(id,name)',
  });
  
  final searchResponse = await http.get(
    searchUrl,
    headers: {'Authorization': 'Bearer $accessToken'},
  );

  final searchData = jsonDecode(searchResponse.body) as Map<String, dynamic>;
  
  if (searchData['files'] != null && (searchData['files'] as List).isNotEmpty) {
    return searchData['files'][0]['id'] as String;
  }

  return null;
}

Future<bool> backupExists(String accessToken) async {
  try {
    final mainFolderId = await _getOrCreateFolder(accessToken, _folderName);
    final backupFolderId = await _getOrCreateFolder(accessToken, _backupSubfolderName, mainFolderId);
    final fileId = await _findBackupFile(accessToken, backupFolderId);
    return fileId != null;
  } catch (error) {
    debugPrint('Error checking backup exists: $error');
    return false;
  }
}

Future<Map<String, dynamic>> uploadToDrive(String accessToken) async {
  final tempDir = await getTemporaryDirectory();
  final tempBackupPath = '${tempDir.path}/temp_backup.json';

  try {
    final backupJson = await exportBackupData();
    final tempFile = File(tempBackupPath);
    await tempFile.writeAsString(backupJson);

    final mainFolderId = await _getOrCreateFolder(accessToken, _folderName);
    final backupFolderId = await _getOrCreateFolder(accessToken, _backupSubfolderName, mainFolderId);
    final existingFileId = await _findBackupFile(accessToken, backupFolderId);

    if (existingFileId != null) {
      final mediaUrl = Uri.https('www.googleapis.com', '/upload/drive/v3/files/$existingFileId', {
        'uploadType': 'multipart',
      });
      
      final request = http.MultipartRequest('PATCH', mediaUrl);
      request.headers['Authorization'] = 'Bearer $accessToken';
      request.files.add(
        await http.MultipartFile.fromPath('file', tempBackupPath, filename: _backupFileName),
      );
      request.fields['metadata'] = jsonEncode({'name': _backupFileName});

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (!response.statusCode.isBetween(200, 299)) {
        return {'success': false, 'message': 'خطأ في تحديث الملف: ${response.statusCode}'};
      }
    } else {
      final mediaUrl = Uri.https('www.googleapis.com', '/upload/drive/v3/files', {
        'uploadType': 'multipart',
      });
      
      final request = http.MultipartRequest('POST', mediaUrl);
      request.headers['Authorization'] = 'Bearer $accessToken';
      request.files.add(
        await http.MultipartFile.fromPath('file', tempBackupPath, filename: _backupFileName),
      );
      request.fields['metadata'] = jsonEncode({
        'name': _backupFileName,
        'parents': [backupFolderId],
      });

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      if (!response.statusCode.isBetween(200, 299)) {
        return {'success': false, 'message': 'خطأ في إنشاء الملف: ${response.statusCode}'};
      }
    }

    return {'success': true, 'message': 'تم رفع النسخة الاحتياطية إلى Google Drive بنجاح!'};
  } catch (error) {
    debugPrint('Upload to Drive error: $error');
    return {'success': false, 'message': 'حدث خطأ أثناء رفع النسخة الاحتياطية'};
  } finally {
    try {
      final tempFile = File(tempBackupPath);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    } catch (e) {
      debugPrint('Error deleting temp backup file: $e');
    }
  }
}

Future<Map<String, dynamic>> downloadFromDrive(String accessToken) async {
  final tempDir = await getTemporaryDirectory();
  final tempBackupPath = '${tempDir.path}/temp_backup.json';

  try {
    final mainFolderId = await _getOrCreateFolder(accessToken, _folderName);
    final backupFolderId = await _getOrCreateFolder(accessToken, _backupSubfolderName, mainFolderId);
    final fileId = await _findBackupFile(accessToken, backupFolderId);

    if (fileId == null) {
      return {'success': false, 'message': 'لم يتم العثور على نسخة احتياطية على Google Drive'};
    }

    final downloadUrl = Uri.https('www.googleapis.com', '/drive/v3/files/$fileId', {'alt': 'media'});
    final response = await http.get(
      downloadUrl,
      headers: {'Authorization': 'Bearer $accessToken'},
    );

    if (!response.statusCode.isBetween(200, 299)) {
      return {'success': false, 'message': 'خطأ في تحميل النسخة الاحتياطية'};
    }

    final tempFile = File(tempBackupPath);
    await tempFile.writeAsBytes(response.bodyBytes);

    final backupJson = await tempFile.readAsString();
    final importResult = await importBackupData(backupJson);

    return importResult;
  } catch (error) {
    debugPrint('Download from Drive error: $error');
    return {'success': false, 'message': 'حدث خطأ أثناء استعادة النسخة الاحتياطية'};
  } finally {
    try {
      final tempFile = File(tempBackupPath);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
    } catch (e) {
      debugPrint('Error deleting temp backup file: $e');
    }
  }
}

extension _IntRange on int {
  bool isBetween(int lower, int upper) {
    return this >= lower && this <= upper;
  }
}
