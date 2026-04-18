import '../../core/constants.dart';
import 'transfer_file.dart';

class TransferRecord {
  final String id;
  final String fileName;
  final int fileSize;
  final FileType fileType;
  final TransferDirection direction;
  final TransferStatus status;
  final DateTime timestamp;
  final String? savePath;
  final String? errorMessage;
  final String? senderDeviceName;
  final String? receiverDeviceName;
  final int? transferDurationMs;

  TransferRecord({
    required this.id,
    required this.fileName,
    required this.fileSize,
    required this.fileType,
    required this.direction,
    required this.status,
    required this.timestamp,
    this.savePath,
    this.errorMessage,
    this.senderDeviceName,
    this.receiverDeviceName,
    this.transferDurationMs,
  });

  factory TransferRecord.fromTransferFile(
    TransferFile file, {
    required TransferDirection direction,
    TransferStatus status = TransferStatus.pending,
    String? savePath,
    String? senderDeviceName,
    String? receiverDeviceName,
  }) {
    return TransferRecord(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      fileName: file.name,
      fileSize: file.size,
      fileType: file.fileType,
      direction: direction,
      status: status,
      timestamp: DateTime.now(),
      savePath: savePath ?? file.path,
      senderDeviceName: senderDeviceName,
      receiverDeviceName: receiverDeviceName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fileName': fileName,
      'fileSize': fileSize,
      'fileType': fileType.toString().split('.').last,
      'direction': direction.toString().split('.').last,
      'status': status.toString().split('.').last,
      'timestamp': timestamp.millisecondsSinceEpoch,
      'savePath': savePath,
      'errorMessage': errorMessage,
      'senderDeviceName': senderDeviceName,
      'receiverDeviceName': receiverDeviceName,
      'transferDurationMs': transferDurationMs,
    };
  }

  factory TransferRecord.fromMap(Map<String, dynamic> map) {
    return TransferRecord(
      id: map['id'] ?? '',
      fileName: map['fileName'] ?? '',
      fileSize: map['fileSize'] ?? 0,
      fileType: FileType.values.firstWhere(
        (e) => e.toString().split('.').last == map['fileType'],
        orElse: () => FileType.unknown,
      ),
      direction: TransferDirection.values.firstWhere(
        (e) => e.toString().split('.').last == map['direction'],
        orElse: () => TransferDirection.received,
      ),
      status: TransferStatus.values.firstWhere(
        (e) => e.toString().split('.').last == map['status'],
        orElse: () => TransferStatus.pending,
      ),
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] ?? 0),
      savePath: map['savePath'],
      errorMessage: map['errorMessage'],
      senderDeviceName: map['senderDeviceName'],
      receiverDeviceName: map['receiverDeviceName'],
      transferDurationMs: map['transferDurationMs'],
    );
  }

  String get formattedSize {
    if (fileSize < 1024) return '$fileSize B';
    if (fileSize < 1024 * 1024) return '${(fileSize / 1024).toStringAsFixed(1)} KB';
    if (fileSize < 1024 * 1024 * 1024) return '${(fileSize / (1024 * 1024)).toStringAsFixed(1)} MB';
    return '${(fileSize / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  String get formattedTimestamp {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final recordDate = DateTime(timestamp.year, timestamp.month, timestamp.day);

    if (recordDate == today) {
      return _formatTime(timestamp);
    } else if (recordDate == today.subtract(const Duration(days: 1))) {
      return 'Yesterday ${_formatTime(timestamp)}';
    } else if (now.difference(timestamp).inDays < 7) {
      return _formatDayOfWeek(timestamp);
    } else {
      return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
    }
  }

  String _formatTime(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDayOfWeek(DateTime date) {
    final days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    return days[date.weekday - 1];
  }

  String get formattedDuration {
    if (transferDurationMs == null) return '';
    final seconds = (transferDurationMs! / 1000).round();
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes}m ${remainingSeconds}s';
  }

  TransferRecord copyWith({
    TransferStatus? status,
    String? savePath,
    String? errorMessage,
    String? receiverDeviceName,
    int? transferDurationMs,
  }) {
    return TransferRecord(
      id: id,
      fileName: fileName,
      fileSize: fileSize,
      fileType: fileType,
      direction: direction,
      status: status ?? this.status,
      timestamp: timestamp,
      savePath: savePath ?? this.savePath,
      errorMessage: errorMessage ?? this.errorMessage,
      senderDeviceName: senderDeviceName,
      receiverDeviceName: receiverDeviceName ?? this.receiverDeviceName,
      transferDurationMs: transferDurationMs ?? this.transferDurationMs,
    );
  }

  @override
  String toString() {
    return 'TransferRecord(file: $fileName, direction: $direction, status: $status)';
  }
}
