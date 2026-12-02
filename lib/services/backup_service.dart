import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class BackupService {
  static const String _dbName = 'money_tracker.db';

  /// Returns the file path where the export was saved.
  Future<String?> exportDatabase() async {
    try {
      final dbPath = await getDatabasesPath();
      final dbFile = File(p.join(dbPath, _dbName));

      if (!await dbFile.exists()) return null;

      // Build a friendly timestamped filename.
      final now = DateTime.now();
      final stamp = '${now.year}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}';
      final fileName = 'moneytrack_backup_$stamp.db';

      // Save to the app's external files directory so it's easy to find,
      // then the user can move it to Google Drive / email / etc.
      final dir = await getExternalStorageDirectory();
      // Fall back to app docs dir if external storage unavailable.
      final targetDir = dir ?? await getApplicationDocumentsDirectory();

      final targetFile = File(p.join(targetDir.path, fileName));
      await dbFile.copy(targetFile.path);

      return targetFile.path;
    } catch (e) {
      debugPrint('[backup] export failed: $e');
      return null;
    }
  }

  /// Opens the file picker, replaces the current database with the picked file.
  /// Returns true on success.
  Future<bool> importDatabase() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );

      if (result == null || result.files.isEmpty) {
        return false; // user cancelled
      }

      final pickedPath = result.files.single.path;
      if (pickedPath == null) return false;

      final pickedFile = File(pickedPath);
      if (!await pickedFile.exists()) return false;

      // Sanity check: SQLite files start with "SQLite format 3\0".
      // This prevents importing random files (images, PDFs, etc.)
      // that would corrupt the app on restart.
      final header = await _readHeader(pickedFile);
      if (header != 'SQLite format 3\u0000') {
        return false;
      }

      // Close the current database connection before overwriting.
      final dbPath = await getDatabasesPath();
      final targetFile = File(p.join(dbPath, _dbName));

      await databaseFactory.deleteDatabase(targetFile.path);
      await pickedFile.copy(targetFile.path);

      return true;
    } catch (e) {
      debugPrint('[backup] import failed: $e');
      return false;
    }
  }

  Future<String> _readHeader(File file) async {
    try {
      final raf = await file.open();
      final bytes = await raf.read(16);
      await raf.close();
      return String.fromCharCodes(bytes);
    } catch (_) {
      return '';
    }
  }

  /// Suggested path for the user to find their backup after export.
  Future<String> getBackupDirectoryDisplayPath() async {
    final dir = await getExternalStorageDirectory();
    return dir?.path ?? 'Unknown';
  }
}
