import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/storage_service.dart';

final settingsProvider = StateNotifierProvider<SettingsNotifier, SettingsState>((ref) {
  return SettingsNotifier();
});

final deviceNameProvider = FutureProvider<String>((ref) async {
  return await StorageService.getDeviceName();
});

final saveDirectoryProvider = FutureProvider<String>((ref) async {
  return await StorageService.getSaveDirectory();
});

class SettingsState {
  final String deviceName;
  final String saveDirectory;
  final String? themeMode;
  final bool showNotifications;
  final bool autoAccept;
  final bool isLoading;
  final String? error;

  const SettingsState({
    this.deviceName = 'AirBridge Device',
    this.saveDirectory = '',
    this.themeMode,
    this.showNotifications = true,
    this.autoAccept = false,
    this.isLoading = false,
    this.error,
  });

  SettingsState copyWith({
    String? deviceName,
    String? saveDirectory,
    String? themeMode,
    bool? showNotifications,
    bool? autoAccept,
    bool? isLoading,
    String? error,
  }) {
    return SettingsState(
      deviceName: deviceName ?? this.deviceName,
      saveDirectory: saveDirectory ?? this.saveDirectory,
      themeMode: themeMode ?? this.themeMode,
      showNotifications: showNotifications ?? this.showNotifications,
      autoAccept: autoAccept ?? this.autoAccept,
      isLoading: isLoading ?? this.isLoading,
      error: error ?? this.error,
    );
  }
}

class SettingsNotifier extends StateNotifier<SettingsState> {
  SettingsNotifier() : super(const SettingsState()) {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    state = state.copyWith(isLoading: true);
    try {
      final deviceName = await StorageService.getDeviceName();
      final saveDirectory = await StorageService.getSaveDirectory();
      final themeMode = await StorageService.getThemeMode();
      final showNotifications = await StorageService.getShowNotifications();
      final autoAccept = await StorageService.getAutoAccept();

      state = SettingsState(
        deviceName: deviceName,
        saveDirectory: saveDirectory,
        themeMode: themeMode,
        showNotifications: showNotifications,
        autoAccept: autoAccept,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to load settings: $e',
      );
    }
  }

  Future<void> setDeviceName(String name) async {
    if (name.trim().isEmpty) return;
    
    state = state.copyWith(isLoading: true);
    try {
      await StorageService.setDeviceName(name.trim());
      state = state.copyWith(
        deviceName: name.trim(),
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to save device name: $e',
      );
    }
  }

  Future<void> setSaveDirectory(String path) async {
    state = state.copyWith(isLoading: true);
    try {
      await StorageService.setSaveDirectory(path);
      state = state.copyWith(
        saveDirectory: path,
        isLoading: false,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: 'Failed to save directory: $e',
      );
    }
  }

  Future<void> setThemeMode(String mode) async {
    try {
      await StorageService.setThemeMode(mode);
      state = state.copyWith(themeMode: mode);
    } catch (e) {
      state = state.copyWith(error: 'Failed to save theme: $e');
    }
  }

  Future<void> setShowNotifications(bool value) async {
    try {
      await StorageService.setShowNotifications(value);
      state = state.copyWith(showNotifications: value);
    } catch (e) {
      state = state.copyWith(error: 'Failed to save notification setting: $e');
    }
  }

  Future<void> setAutoAccept(bool value) async {
    try {
      await StorageService.setAutoAccept(value);
      state = state.copyWith(autoAccept: value);
    } catch (e) {
      state = state.copyWith(error: 'Failed to save auto-accept setting: $e');
    }
  }

  Future<bool> isSaveDirectoryValid() async {
    return await StorageService.isSaveDirectoryValid();
  }

  void clearError() {
    state = state.copyWith(error: null);
  }
}
