class AppConstants {
  static const String appName = 'AirBridge';
  static const String appVersion = '1.0.0';
  static const String appTagline = 'Fast, secure, peer-to-peer file sharing';

  // Network
  static const int minPort = 8080;
  static const int maxPort = 9000;
  static const int chunkSize = 262144; // 256 KB
  static const int connectionTimeout = 30; // seconds
  static const int transferTimeout = 300; // seconds

  // Token
  static const int tokenLength = 6;
  static const String tokenChars =
      'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // Excluding confusing chars

  // Storage keys
  static const String prefDeviceName = 'device_name';
  static const String prefSaveDirectory = 'save_directory';
  static const String prefThemeMode = 'theme_mode';
  static const String prefShowNotifications = 'show_notifications';
  static const String prefAutoAccept = 'auto_accept';

  // Database
  static const String dbName = 'airbridge.db';
  static const int dbVersion = 1;

  // File types
  static const List<String> imageExtensions = [
    'jpg',
    'jpeg',
    'png',
    'gif',
    'bmp',
    'webp',
    'heic',
    'heif'
  ];
  static const List<String> videoExtensions = [
    'mp4',
    'mov',
    'avi',
    'mkv',
    'flv',
    'wmv',
    'webm',
    'm4v'
  ];
  static const List<String> audioExtensions = [
    'mp3',
    'aac',
    'wav',
    'flac',
    'ogg',
    'm4a',
    'wma'
  ];
  static const List<String> documentExtensions = [
    'pdf',
    'doc',
    'docx',
    'txt',
    'rtf',
    'pages',
    'epub'
  ];
  static const List<String> archiveExtensions = [
    'zip',
    'rar',
    '7z',
    'tar',
    'gz',
    'bz2'
  ];
  static const List<String> codeExtensions = [
    'dart',
    'js',
    'ts',
    'html',
    'css',
    'py',
    'java',
    'cpp',
    'c',
    'h',
    'swift',
    'go',
    'rs',
    'php',
    'rb'
  ];

  // UI
  static const double maxContentWidth = 600;
  static const Duration animationDuration = Duration(milliseconds: 300);
  static const Duration longAnimationDuration = Duration(milliseconds: 500);
}

enum TransferStatus {
  pending,
  inProgress,
  completed,
  failed,
  cancelled,
}

enum TransferDirection {
  sent,
  received,
}

enum FileType {
  image,
  video,
  audio,
  document,
  archive,
  code,
  unknown,
}

extension FileTypeExtension on String {
  FileType get toFileType {
    final ext = toLowerCase().split('.').last;
    if (AppConstants.imageExtensions.contains(ext)) return FileType.image;
    if (AppConstants.videoExtensions.contains(ext)) return FileType.video;
    if (AppConstants.audioExtensions.contains(ext)) return FileType.audio;
    if (AppConstants.documentExtensions.contains(ext)) return FileType.document;
    if (AppConstants.archiveExtensions.contains(ext)) return FileType.archive;
    if (AppConstants.codeExtensions.contains(ext)) return FileType.code;
    return FileType.unknown;
  }
}

// Helper function for getting FileType from extension string
FileType getFileTypeFromExtension(String? extension) {
  if (extension == null || extension.isEmpty) return FileType.unknown;
  final ext = extension.toLowerCase().replaceAll('.', '');
  if (AppConstants.imageExtensions.contains(ext)) return FileType.image;
  if (AppConstants.videoExtensions.contains(ext)) return FileType.video;
  if (AppConstants.audioExtensions.contains(ext)) return FileType.audio;
  if (AppConstants.documentExtensions.contains(ext)) return FileType.document;
  if (AppConstants.archiveExtensions.contains(ext)) return FileType.archive;
  if (AppConstants.codeExtensions.contains(ext)) return FileType.code;
  return FileType.unknown;
}
