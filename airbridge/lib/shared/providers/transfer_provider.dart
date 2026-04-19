import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../models/transfer_file.dart';
import '../models/transfer_record.dart';
import '../models/connection_info.dart';
import '../services/transfer_server.dart';
import '../services/database_service.dart';
import '../services/storage_service.dart';

final transferServerProvider =
    StateNotifierProvider<TransferServerNotifier, TransferServerState>((ref) {
  return TransferServerNotifier();
});

final transferClientProvider =
    StateNotifierProvider<TransferClientNotifier, TransferClientState>((ref) {
  return TransferClientNotifier();
});

// Server-side state
class TransferServerState {
  final bool isRunning;
  final String? ip;
  final int? port;
  final String? token;
  final List<TransferFile> files;
  final Map<String, int> fileProgress; // fileId -> bytes sent
  final TransferStatus status;
  final String? error;
  final int currentFileIndex;
  final String? connectedDevice;
  final bool hasConnectionRequest;
  final String? pendingDeviceName;
  final bool isConnectionApproved;
  final Set<String> completedFiles; // Track completed file IDs

  const TransferServerState({
    this.isRunning = false,
    this.ip,
    this.port,
    this.token,
    this.files = const [],
    this.fileProgress = const {},
    this.status = TransferStatus.pending,
    this.error,
    this.currentFileIndex = 0,
    this.connectedDevice,
    this.hasConnectionRequest = false,
    this.pendingDeviceName,
    this.isConnectionApproved = false,
    this.completedFiles = const {},
  });

  TransferServerState copyWith({
    bool? isRunning,
    String? ip,
    int? port,
    String? token,
    List<TransferFile>? files,
    Map<String, int>? fileProgress,
    TransferStatus? status,
    String? error,
    int? currentFileIndex,
    String? connectedDevice,
    bool? hasConnectionRequest,
    String? pendingDeviceName,
    bool? isConnectionApproved,
    Set<String>? completedFiles,
  }) {
    return TransferServerState(
      isRunning: isRunning ?? this.isRunning,
      ip: ip ?? this.ip,
      port: port ?? this.port,
      token: token ?? this.token,
      files: files ?? this.files,
      fileProgress: fileProgress ?? this.fileProgress,
      status: status ?? this.status,
      error: error,
      currentFileIndex: currentFileIndex ?? this.currentFileIndex,
      connectedDevice: connectedDevice ?? this.connectedDevice,
      hasConnectionRequest: hasConnectionRequest ?? this.hasConnectionRequest,
      pendingDeviceName: pendingDeviceName ?? this.pendingDeviceName,
      isConnectionApproved: isConnectionApproved ?? this.isConnectionApproved,
      completedFiles: completedFiles ?? this.completedFiles,
    );
  }

  double get totalProgress {
    if (files.isEmpty) return 0;
    var totalBytes = 0;
    var sentBytes = 0;
    for (final file in files) {
      totalBytes += file.size;
      sentBytes += fileProgress[file.id] ?? 0;
    }
    return totalBytes > 0 ? sentBytes / totalBytes : 0;
  }

  String get formattedProgress {
    return '${(totalProgress * 100).toStringAsFixed(1)}%';
  }
}

class TransferServerNotifier extends StateNotifier<TransferServerState> {
  TransferServer? _server;

  TransferServerNotifier() : super(const TransferServerState());

  Future<void> startServer(List<TransferFile> files) async {
    try {
      final ip = await Utils.getLocalIpAddress();
      if (ip == null) {
        throw Exception(
            'Could not determine local IP address. Make sure you are connected to WiFi.');
      }

      final port = await Utils.findFreePort();
      final token = Utils.generateToken();

      _server = TransferServer(
        token: token,
        port: port,
        files: files,
        onProgress: _onProgress,
        onComplete: _onComplete,
        onError: _onError,
        onCancelled: _onCancelled,
        onConnectionRequest: _onConnectionRequest,
        onConnectionResponse: _onConnectionResponse,
        onFileStart: _onFileStart,
      );

      await _server!.start();

      state = TransferServerState(
        isRunning: true,
        ip: ip,
        port: port,
        token: token,
        files: files,
        fileProgress: {for (var f in files) f.id: 0},
        status: TransferStatus.pending,
        currentFileIndex: 0,
        connectedDevice: null,
      );
    } catch (e) {
      state = TransferServerState(
        error: 'Failed to start server: $e',
        files: files,
      );
    }
  }

  void _onProgress(String fileId, int bytesSent) {
    final newProgress = Map<String, int>.from(state.fileProgress);
    newProgress[fileId] = bytesSent;
    state = state.copyWith(
      fileProgress: newProgress,
      status: TransferStatus.inProgress,
    );
  }

  void _onFileStart(int fileIndex) {
    state = state.copyWith(
      currentFileIndex: fileIndex,
      status: TransferStatus.inProgress,
    );
  }

  void _onComplete(String fileId) async {
    final file = state.files.firstWhere((f) => f.id == fileId);

    // Add to completed files set
    final newCompleted = Set<String>.from(state.completedFiles)..add(fileId);

    // Save to history
    final record = TransferRecord.fromTransferFile(
      file,
      direction: TransferDirection.sent,
      status: TransferStatus.completed,
      senderDeviceName: await StorageService.getDeviceName(),
      receiverDeviceName: state.connectedDevice,
    );
    await DatabaseService.insertTransfer(record);

    // Check if all files completed
    final allCompleted = newCompleted.length >= state.files.length;

    state = state.copyWith(
      completedFiles: newCompleted,
      status:
          allCompleted ? TransferStatus.completed : TransferStatus.inProgress,
    );
  }

  void _onError(String fileId, String error) {
    state = state.copyWith(
      error: 'Transfer failed for file $fileId: $error',
      status: TransferStatus.failed,
    );
  }

  void _onCancelled() {
    state = state.copyWith(status: TransferStatus.cancelled);
  }

  Future<void> stopServer() async {
    await _server?.stop();
    _server = null;
    state = const TransferServerState();
  }

  void setConnectedDevice(String deviceName) {
    state = state.copyWith(connectedDevice: deviceName);
  }

  void _onConnectionRequest(String deviceName) {
    state = state.copyWith(
      hasConnectionRequest: true,
      pendingDeviceName: deviceName,
    );
  }

  void _onConnectionResponse(bool approved) {
    state = state.copyWith(
      hasConnectionRequest: false,
      isConnectionApproved: approved,
      connectedDevice: approved ? state.pendingDeviceName : null,
    );
  }

  void approveConnection(bool approved) {
    _server?.approveConnection(approved);
  }

  @override
  void dispose() {
    _server?.stop();
    super.dispose();
  }
}

// Client-side state
class TransferClientState {
  final bool isConnecting;
  final bool isTransferring;
  final ConnectionInfo? connectionInfo;
  final List<Map<String, dynamic>>? fileList;
  final Map<String, int> fileProgress; // fileId -> bytes received
  final Map<String, int> fileSizes; // fileId -> total size
  final TransferStatus status;
  final String? error;
  final int currentFileIndex;
  final List<String> completedFiles; // paths of completed files

  const TransferClientState({
    this.isConnecting = false,
    this.isTransferring = false,
    this.connectionInfo,
    this.fileList,
    this.fileProgress = const {},
    this.fileSizes = const {},
    this.status = TransferStatus.pending,
    this.error,
    this.currentFileIndex = 0,
    this.completedFiles = const [],
  });

  TransferClientState copyWith({
    bool? isConnecting,
    bool? isTransferring,
    ConnectionInfo? connectionInfo,
    List<Map<String, dynamic>>? fileList,
    Map<String, int>? fileProgress,
    Map<String, int>? fileSizes,
    TransferStatus? status,
    String? error,
    int? currentFileIndex,
    List<String>? completedFiles,
  }) {
    return TransferClientState(
      isConnecting: isConnecting ?? this.isConnecting,
      isTransferring: isTransferring ?? this.isTransferring,
      connectionInfo: connectionInfo ?? this.connectionInfo,
      fileList: fileList ?? this.fileList,
      fileProgress: fileProgress ?? this.fileProgress,
      fileSizes: fileSizes ?? this.fileSizes,
      status: status ?? this.status,
      error: error,
      currentFileIndex: currentFileIndex ?? this.currentFileIndex,
      completedFiles: completedFiles ?? this.completedFiles,
    );
  }

  double get totalProgress {
    if (fileList == null || fileList!.isEmpty) return 0;
    var totalBytes = 0;
    var receivedBytes = 0;
    for (final file in fileList!) {
      final id = file['id'] as String;
      final size = file['size'] as int;
      totalBytes += size;
      receivedBytes += fileProgress[id] ?? 0;
    }
    return totalBytes > 0 ? receivedBytes / totalBytes : 0;
  }

  String get formattedProgress {
    return '${(totalProgress * 100).toStringAsFixed(1)}%';
  }
}

class TransferClientNotifier extends StateNotifier<TransferClientState> {
  TransferClient? _client;

  TransferClientNotifier() : super(const TransferClientState());

  Future<void> connect(ConnectionInfo info) async {
    state = state.copyWith(
      isConnecting: true,
      connectionInfo: info,
      error: null,
    );

    try {
      final saveDir = await StorageService.getSaveDirectory();
      _client = TransferClient(
        connectionInfo: info,
        saveDirectory: saveDir,
        onProgress: _onProgress,
        onComplete: _onComplete,
        onError: _onError,
        onCancelled: _onCancelled,
      );

      final success = await _client!.handshake();
      if (!success) {
        throw Exception(
            'Handshake failed. Invalid token or server not reachable.');
      }

      final files = await _client!.getFileList();

      state = state.copyWith(
        isConnecting: false,
        fileList: files,
        fileSizes: {for (var f in files) f['id'] as String: f['size'] as int},
      );
    } catch (e) {
      state = state.copyWith(
        isConnecting: false,
        error: 'Connection failed: $e',
      );
    }
  }

  Future<void> startTransfer() async {
    if (state.fileList == null || state.connectionInfo == null) return;

    state = state.copyWith(
      isTransferring: true,
      status: TransferStatus.inProgress,
    );

    try {
      for (var i = 0; i < state.fileList!.length; i++) {
        if (_client?.isCancelled ?? false) break;

        state = state.copyWith(currentFileIndex: i);
        await _client!.downloadFile(
          state.fileList![i],
          i,
          state.fileList!.length,
        );
      }

      if (!(_client?.isCancelled ?? false)) {
        state = state.copyWith(status: TransferStatus.completed);
      }
    } catch (e) {
      if (!(_client?.isCancelled ?? false)) {
        state = state.copyWith(
          error: 'Transfer failed: $e',
          status: TransferStatus.failed,
        );
      }
    } finally {
      state = state.copyWith(isTransferring: false);
    }
  }

  void _onProgress(String fileId, int bytesReceived, int totalBytes) {
    final newProgress = Map<String, int>.from(state.fileProgress);
    newProgress[fileId] = bytesReceived;
    state = state.copyWith(fileProgress: newProgress);
  }

  void _onComplete(String fileId, String path) async {
    final file = state.fileList?.firstWhere((f) => f['id'] == fileId);
    if (file != null) {
      // Save to history
      final record = TransferRecord(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        fileName: file['name'] as String,
        fileSize: file['size'] as int,
        fileType: getFileTypeFromExtension(file['name'] as String),
        direction: TransferDirection.received,
        status: TransferStatus.completed,
        timestamp: DateTime.now(),
        savePath: path,
        senderDeviceName: state.connectionInfo?.deviceName,
        receiverDeviceName: await StorageService.getDeviceName(),
      );
      await DatabaseService.insertTransfer(record);
    }

    state = state.copyWith(
      completedFiles: [...state.completedFiles, path],
    );
  }

  void _onError(String fileId, String error) {
    state = state.copyWith(
      error: 'Download failed for file $fileId: $error',
      status: TransferStatus.failed,
    );
  }

  void _onCancelled() {
    state = state.copyWith(status: TransferStatus.cancelled);
  }

  Future<void> cancel() async {
    await _client?.cancel();
  }

  void reset() {
    _client = null;
    state = const TransferClientState();
  }

  @override
  void dispose() {
    _client?.cancel();
    super.dispose();
  }
}
