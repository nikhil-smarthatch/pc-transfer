import 'dart:io';
import 'dart:math';
import 'dart:convert';
import 'package:intl/intl.dart';
import 'constants.dart';

class Utils {
  static String generateToken() {
    final random = Random.secure();
    final chars = AppConstants.tokenChars.split('');
    return List.generate(
      AppConstants.tokenLength,
      (_) => chars[random.nextInt(chars.length)],
    ).join();
  }

  static String formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  static String formatTransferSpeed(double bytesPerSecond) {
    return '${formatFileSize(bytesPerSecond.toInt())}/s';
  }

  static String formatDuration(Duration duration) {
    if (duration.inHours > 0) {
      return '${duration.inHours}h ${duration.inMinutes.remainder(60)}m';
    } else if (duration.inMinutes > 0) {
      return '${duration.inMinutes}m ${duration.inSeconds.remainder(60)}s';
    } else {
      return '${duration.inSeconds}s';
    }
  }

  static String formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(timestamp.year, timestamp.month, timestamp.day);

    if (date == today) {
      return 'Today, ${DateFormat('HH:mm').format(timestamp)}';
    } else if (date == today.subtract(const Duration(days: 1))) {
      return 'Yesterday, ${DateFormat('HH:mm').format(timestamp)}';
    } else if (now.difference(timestamp).inDays < 7) {
      return DateFormat('EEEE, HH:mm').format(timestamp);
    } else {
      return DateFormat('MMM d, yyyy').format(timestamp);
    }
  }

  static String getFileIcon(String fileName) {
    final ext = fileName.split('.').last.toLowerCase();
    
    if (AppConstants.imageExtensions.contains(ext)) return 'image';
    if (AppConstants.videoExtensions.contains(ext)) return 'video';
    if (AppConstants.audioExtensions.contains(ext)) return 'audio';
    if (AppConstants.documentExtensions.contains(ext)) return 'document';
    if (AppConstants.archiveExtensions.contains(ext)) return 'archive';
    if (AppConstants.codeExtensions.contains(ext)) return 'code';
    return 'file';
  }

  static Future<String?> getLocalIpAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLinkLocal: false,
      );

      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          // Skip loopback addresses
          if (addr.address.startsWith('127.')) continue;
          // Skip virtual interfaces
          if (interface.name.toLowerCase().contains('virtual') ||
              interface.name.toLowerCase().contains('vmware') ||
              interface.name.toLowerCase().contains('docker')) continue;
          
          // Prefer WiFi or Ethernet interfaces
          if (interface.name.toLowerCase().contains('wlan') ||
              interface.name.toLowerCase().contains('wi-fi') ||
              interface.name.toLowerCase().contains('eth') ||
              interface.name.toLowerCase().contains('en')) {
            return addr.address;
          }
        }
      }

      // Fallback to first non-loopback address
      for (final interface in interfaces) {
        for (final addr in interface.addresses) {
          if (!addr.address.startsWith('127.')) {
            return addr.address;
          }
        }
      }
    } catch (e) {
      return null;
    }
    return null;
  }

  static int findAvailablePort() {
    final random = Random();
    return AppConstants.minPort + random.nextInt(AppConstants.maxPort - AppConstants.minPort);
  }

  static String encodeConnectionInfo(String ip, int port, String token, String deviceName) {
    final data = {
      'ip': ip,
      'port': port,
      'token': token,
      'device': deviceName,
      'v': AppConstants.appVersion,
    };
    return jsonEncode(data);
  }

  static Map<String, dynamic>? decodeConnectionInfo(String qrData) {
    try {
      return jsonDecode(qrData) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }

  static Future<bool> isPortAvailable(int port) async {
    try {
      final server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
      await server.close();
      return true;
    } catch (e) {
      return false;
    }
  }

  static Future<int> findFreePort() async {
    for (var i = 0; i < 100; i++) {
      final port = findAvailablePort();
      if (await isPortAvailable(port)) {
        return port;
      }
    }
    throw Exception('Could not find an available port');
  }

  static String sanitizeFileName(String fileName) {
    // Remove or replace characters that are invalid in file names
    return fileName
        .replaceAll(RegExp(r'[<>":/\\|?*]'), '_')
        .trim();
  }

  static String getUniqueFileName(String directory, String fileName) {
    final file = File('$directory/$fileName');
    if (!file.existsSync()) return fileName;

    final nameWithoutExt = fileName.substring(0, fileName.lastIndexOf('.'));
    final ext = fileName.substring(fileName.lastIndexOf('.'));
    var counter = 1;

    while (true) {
      final newName = '$nameWithoutExt ($counter)$ext';
      final newFile = File('$directory/$newName');
      if (!newFile.existsSync()) return newName;
      counter++;
    }
  }
}

class ChunkedStream {
  final Stream<List<int>> source;
  final int chunkSize;

  ChunkedStream(this.source, {this.chunkSize = AppConstants.chunkSize});

  Stream<Chunk> get chunks async* {
    var buffer = <int>[];
    
    await for (final data in source) {
      buffer.addAll(data);
      
      while (buffer.length >= chunkSize) {
        yield Chunk(
          data: buffer.sublist(0, chunkSize),
          isLast: false,
        );
        buffer = buffer.sublist(chunkSize);
      }
    }
    
    if (buffer.isNotEmpty) {
      yield Chunk(
        data: buffer,
        isLast: true,
      );
    }
  }
}

class Chunk {
  final List<int> data;
  final bool isLast;

  Chunk({required this.data, required this.isLast});
}

class TransferProgress {
  final String fileName;
  final int fileSize;
  final int bytesTransferred;
  final int currentFileIndex;
  final int totalFiles;
  final DateTime startTime;

  TransferProgress({
    required this.fileName,
    required this.fileSize,
    required this.bytesTransferred,
    required this.currentFileIndex,
    required this.totalFiles,
    required this.startTime,
  });

  double get progress => fileSize > 0 ? bytesTransferred / fileSize : 0;
  
  double get overallProgress {
    final fileProgress = progress;
    return (currentFileIndex + fileProgress) / totalFiles;
  }

  String get formattedProgress => '${(progress * 100).toStringAsFixed(1)}%';
  
  double get speed {
    final elapsed = DateTime.now().difference(startTime).inMilliseconds / 1000;
    if (elapsed <= 0) return 0;
    return bytesTransferred / elapsed;
  }

  String get formattedSpeed => Utils.formatTransferSpeed(speed);

  Duration? get eta {
    if (speed <= 0) return null;
    final remainingBytes = fileSize - bytesTransferred;
    final remainingSeconds = remainingBytes / speed;
    return Duration(seconds: remainingSeconds.ceil());
  }

  String get formattedEta {
    final estimated = eta;
    return estimated != null ? Utils.formatDuration(estimated) : 'Calculating...';
  }
}
