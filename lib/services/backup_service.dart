import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import '../config/environment.dart';
import '../db/database.dart';

const String _backupTokenKey = 'backup_token';
const String _backupServerUrlKey = 'backup_server_url';

class ServerConfig {
  final String url;
  final String token;

  ServerConfig({required this.url, required this.token});
}

Future<void> saveServerConfig(String url, String token) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_backupServerUrlKey, url);
  await prefs.setString(_backupTokenKey, token);
}

Future<ServerConfig?> getServerConfig() async {
  final prefs = await SharedPreferences.getInstance();
  final url = prefs.getString(_backupServerUrlKey);
  final token = prefs.getString(_backupTokenKey);
  
  if (token == null) {
    return null;
  }
  
  final effectiveUrl = url ?? Environment.backupServerUrl;
  
  if (effectiveUrl == null || effectiveUrl.trim().isEmpty) {
    return null;
  }
  
  return ServerConfig(url: effectiveUrl, token: token);
}

Future<Map<String, dynamic>> uploadBackup() async {
  final config = await getServerConfig();
  if (config == null) {
    return {'success': false, 'message': 'لم يتم تكوين إعدادات السيرفر'};
  }

  final appDocDir = await getApplicationDocumentsDirectory();
  final dbPath = '${appDocDir.path}/stockflow.db';

  try {
    final dbFile = File(dbPath);
    if (!await dbFile.exists()) {
      return {'success': false, 'message': 'لم يتم العثور على ملف قاعدة البيانات'};
    }

    final request = http.MultipartRequest('POST', Uri.parse('${config.url}/backup'));
    request.headers['Authorization'] = 'Bearer ${config.token}';
    request.files.add(
      await http.MultipartFile.fromPath('file', dbPath, filename: 'stockflow.db'),
    );

    final streamedResponse = await request.send();
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      Map<String, dynamic>? errorData;
      try {
        errorData = jsonDecode(response.body) as Map<String, dynamic>;
      } catch (e) {
        // ignore
      }
      return {
        'success': false,
        'message': errorData?['error'] ?? "خطأ ${response.statusCode}"
      };
    }

    return {'success': true, 'message': 'تم رفع النسخة الاحتياطية بنجاح!'};
  } catch (error) {
    debugPrint('Upload error: $error');
    return {'success': false, 'message': 'حدث خطأ أثناء رفع النسخة الاحتياطية'};
  }
}

Future<Map<String, dynamic>> restoreBackup(BuildContext context) async {
  final config = await getServerConfig();
  if (config == null) {
    return {'success': false, 'message': 'لم يتم تكوين إعدادات السيرفر'};
  }

  final appDocDir = await getApplicationDocumentsDirectory();
  final dbPath = '${appDocDir.path}/stockflow.db';
  final tempBackupPath = '${appDocDir.path}/temp_backup.db';

  try {
    final response = await http.get(
      Uri.parse('${config.url}/backup/latest'),
      headers: {'Authorization': 'Bearer ${config.token}'},
    );

    if (response.statusCode < 200 || response.statusCode >= 300) {
      return {'success': false, 'message': 'خطأ في تحميل النسخة الاحتياطية'};
    }

    final tempFile = File(tempBackupPath);
    await tempFile.writeAsBytes(response.bodyBytes);

    // Close database connection before replacing file
    final db = await initDatabase();
    await db.close();
    resetDatabaseInstance();

    await tempFile.rename(dbPath);

    if (context.mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('تمت الاستعادة بنجاح'),
          content: const Text('يرجى إعادة تشغيل التطبيق لتفعيل قاعدة البيانات الجديدة'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('موافق'),
            ),
          ],
        ),
      );
    }

    return {'success': true, 'message': 'تم استعادة النسخة الاحتياطية بنجاح!'};
  } catch (error) {
    debugPrint('Restore error: $error');
    return {'success': false, 'message': 'حدث خطأ أثناء استعادة النسخة الاحتياطية'};
  }
}
