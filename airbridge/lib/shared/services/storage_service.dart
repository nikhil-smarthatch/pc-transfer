import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../../core/constants.dart';

class StorageService {
  static SharedPreferences? _prefs;
  static String? _cachedDeviceName;
  static String? _cachedSaveDirectory;

  static Future<void> initialize() async {
    _prefs = await SharedPreferences.getInstance();
  }

  // Device Name
  static Future<String> getDeviceName() async {
    if (_cachedDeviceName != null) return _cachedDeviceName!;
    
    final stored = _prefs?.getString(AppConstants.prefDeviceName);
    if (stored != null && stored.isNotEmpty) {
      _cachedDeviceName = stored;
      return stored;
    }

    // Default: try to get hostname or generate a friendly name
    String defaultName;
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        defaultName = 'Mobile Device';
      } else {
        defaultName = Platform.localHostname;
      }
    } catch (e) {
      defaultName = 'AirBridge Device';
    }
    
    await setDeviceName(defaultName);
    return defaultName;
  }

  static Future<void> setDeviceName(String name) async {
    _cachedDeviceName = name;
    await _prefs?.setString(AppConstants.prefDeviceName, name);
  }

  // Save Directory
  static Future<String> getSaveDirectory() async {
    if (_cachedSaveDirectory != null) return _cachedSaveDirectory!;
    
    final stored = _prefs?.getString(AppConstants.prefSaveDirectory);
    if (stored != null && stored.isNotEmpty) {
      _cachedSaveDirectory = stored;
      return stored;
    }

    // Default: platform-specific downloads folder
    final defaultDir = await _getDefaultSaveDirectory();
    await setSaveDirectory(defaultDir);
    return defaultDir;
  }

  static Future<String> _getDefaultSaveDirectory() async {
    try {
      if (Platform.isAndroid) {
        final dir = Directory('/storage/emulated/0/Download');
        if (await dir.exists()) return dir.path;
      }
      
      final downloadsDir = await getDownloadsDirectory();
      if (downloadsDir != null) return downloadsDir.path;
      
      final appDir = await getApplicationDocumentsDirectory();
      final airbridgeDir = Directory('${appDir.path}/AirBridge');
      if (!await airbridgeDir.exists()) {
        await airbridgeDir.create(recursive: true);
      }
      return airbridgeDir.path;
    } catch (e) {
      // Fallback to temporary directory
      final tempDir = await getTemporaryDirectory();
      return tempDir.path;
    }
  }

  static Future<void> setSaveDirectory(String path) async {
    _cachedSaveDirectory = path;
    await _prefs?.setString(AppConstants.prefSaveDirectory, path);
  }

  static Future<bool> isSaveDirectoryValid() async {
    final path = await getSaveDirectory();
    try {
      final dir = Directory(path);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      // Test if we can write
      final testFile = File('$path/.test_${DateTime.now().millisecondsSinceEpoch}');
      await testFile.writeAsString('test');
      await testFile.delete();
      return true;
    } catch (e) {
      return false;
    }
  }

  // Theme Mode
  static Future<String?> getThemeMode() async {
    return _prefs?.getString(AppConstants.prefThemeMode);
  }

  static Future<void> setThemeMode(String mode) async {
    await _prefs?.setString(AppConstants.prefThemeMode, mode);
  }

  // Notifications
  static Future<bool> getShowNotifications() async {
    return _prefs?.getBool(AppConstants.prefShowNotifications) ?? true;
  }

  static Future<void> setShowNotifications(bool value) async {
    await _prefs?.setBool(AppConstants.prefShowNotifications, value);
  }

  // Auto Accept
  static Future<bool> getAutoAccept() async {
    return _prefs?.getBool(AppConstants.prefAutoAccept) ?? false;
  }

  static Future<void> setAutoAccept(bool value) async {
    await _prefs?.setBool(AppConstants.prefAutoAccept, value);
  }

  // Clear all preferences
  static Future<void> clear() async {
    await _prefs?.clear();
    _cachedDeviceName = null;
    _cachedSaveDirectory = null;
  }
}
