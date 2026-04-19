import 'dart:io';
import '../../core/constants.dart';

class TransferFile {
  final String id;
  final String name;
  final String path;
  final int size;
  final String? mimeType;
  final FileType fileType;

  TransferFile({
    required this.id,
    required this.name,
    required this.path,
    required this.size,
    this.mimeType,
    required this.fileType,
  });

  factory TransferFile.fromPlatformFile(dynamic platformFile) {
    return TransferFile(
      id: platformFile.identifier ??
          DateTime.now().millisecondsSinceEpoch.toString(),
      name: platformFile.name,
      path: platformFile.path ?? '',
      size: platformFile.size,
      mimeType: platformFile.extension != null
          ? 'application/${platformFile.extension}'
          : null,
      fileType: getFileTypeFromExtension(platformFile.extension),
    );
  }

  factory TransferFile.fromPath(String filePath) {
    final file = File(filePath);
    final name = filePath.split('/').last;
    final ext = name.contains('.') ? name.split('.').last : '';

    return TransferFile(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      path: filePath,
      size: file.existsSync() ? file.lengthSync() : 0,
      mimeType: ext.isNotEmpty ? 'application/$ext' : null,
      fileType: getFileTypeFromExtension(ext),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'size': size,
      'mimeType': mimeType,
      'fileType': fileType.toString().split('.').last,
    };
  }

  factory TransferFile.fromJson(Map<String, dynamic> json) {
    return TransferFile(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      path: json['path'] ?? '',
      size: json['size'] ?? 0,
      mimeType: json['mimeType'],
      fileType: FileType.values.firstWhere(
        (e) => e.toString().split('.').last == json['fileType'],
        orElse: () => FileType.unknown,
      ),
    );
  }

  String get formattedSize {
    if (size < 1024) return '$size B';
    if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
    if (size < 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  bool get exists {
    if (path.isEmpty) return false;
    return File(path).existsSync();
  }

  Stream<List<int>> readAsStream() {
    if (!exists) throw Exception('File does not exist: $path');
    return File(path).openRead();
  }

  Future<List<int>> readAsBytes() async {
    if (!exists) throw Exception('File does not exist: $path');
    return File(path).readAsBytes();
  }

  TransferFile copyWith({
    String? id,
    String? name,
    String? path,
    int? size,
    String? mimeType,
    FileType? fileType,
  }) {
    return TransferFile(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      size: size ?? this.size,
      mimeType: mimeType ?? this.mimeType,
      fileType: fileType ?? this.fileType,
    );
  }

  @override
  String toString() =>
      'TransferFile(name: $name, size: $formattedSize, type: $fileType)';
}
