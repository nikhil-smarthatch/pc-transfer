import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../models/transfer_file.dart';
import '../models/connection_info.dart';

class TransferServer {
  HttpServer? _server;
  final String token;
  final int port;
  final List<TransferFile> files;
  final Function(String fileId, int bytesSent) onProgress;
  final Function(String fileId) onComplete;
  final Function(String fileId, String error) onError;
  final Function() onCancelled;
  final Function(String deviceName)? onConnectionRequest;
  final Function(bool approved)? onConnectionResponse;
  final Function(int fileIndex)?
      onFileStart; // Called when a new file starts transferring

  bool _isRunning = false;
  bool _isCancelled = false;
  int _currentFileIndex = 0;
  HttpResponse? _currentResponse;

  // Connection approval state
  bool _isConnectionApproved = false;
  String? _pendingDeviceName;
  Completer<bool>? _approvalCompleter;

  TransferServer({
    required this.token,
    required this.port,
    required this.files,
    required this.onProgress,
    required this.onComplete,
    required this.onError,
    required this.onCancelled,
    this.onConnectionRequest,
    this.onConnectionResponse,
    this.onFileStart,
  });

  bool get isRunning => _isRunning;
  bool get isCancelled => _isCancelled;
  int get currentFileIndex => _currentFileIndex;
  int get totalFiles => files.length;
  String? get pendingDeviceName => _pendingDeviceName;
  bool get isConnectionApproved => _isConnectionApproved;

  Future<void> start() async {
    if (_isRunning) return;

    try {
      _server = await HttpServer.bind(InternetAddress.anyIPv4, port);
      _isRunning = true;

      _server!.listen(_handleRequest);
    } catch (e) {
      throw Exception('Failed to start server: $e');
    }
  }

  Future<void> stop() async {
    _isCancelled = true;
    _isRunning = false;

    // Close current response if any
    _currentResponse?.close();
    _currentResponse = null;

    await _server?.close();
    _server = null;
  }

  void _handleRequest(HttpRequest request) async {
    final response = request.response;
    _currentResponse = response;

    try {
      // Add CORS headers
      response.headers.add('Access-Control-Allow-Origin', '*');
      response.headers
          .add('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
      response.headers.add('Access-Control-Allow-Headers',
          'Content-Type, X-Token, X-File-Name, X-File-Size, X-File-Count, X-File-Index');

      if (request.method == 'OPTIONS') {
        response.statusCode = 200;
        await response.close();
        return;
      }

      final path = request.uri.path;

      switch (path) {
        case '/health':
          await _handleHealthCheck(request, response);
          break;
        case '/connect':
          await _handleConnect(request, response);
          break;
        case '/handshake':
          await _handleHandshake(request, response);
          break;
        case '/files':
          await _handleFilesList(request, response);
          break;
        case '/upload':
          await _handleUpload(request, response);
          break;
        case '/cancel':
          await _handleCancel(request, response);
          break;
        default:
          response.statusCode = 404;
          response.write(jsonEncode({'error': 'Not found'}));
          await response.close();
      }
    } catch (e) {
      if (!_isCancelled) {
        response.statusCode = 500;
        response.write(jsonEncode({'error': e.toString()}));
        await response.close();
      }
    }
  }

  Future<void> _handleHealthCheck(
      HttpRequest request, HttpResponse response) async {
    response.statusCode = 200;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode({
      'status': 'ok',
      'files': files.length,
      'ready': _currentFileIndex == 0,
    }));
    await response.close();
  }

  Future<void> _handleConnect(
      HttpRequest request, HttpResponse response) async {
    final requestToken = request.headers.value('X-Token');
    final deviceName =
        request.headers.value('X-Device-Name') ?? 'Unknown Device';

    if (requestToken != token) {
      response.statusCode = 401;
      response.write(jsonEncode({'error': 'Invalid token'}));
      await response.close();
      return;
    }

    // Check if already approved
    if (_isConnectionApproved) {
      response.statusCode = 200;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({
        'success': true,
        'approved': true,
        'files': files
            .map((f) => {
                  'id': f.id,
                  'name': f.name,
                  'size': f.size,
                  'type': f.fileType.toString().split('.').last,
                })
            .toList(),
      }));
      await response.close();
      return;
    }

    // New connection request - notify UI
    _pendingDeviceName = deviceName;
    onConnectionRequest?.call(deviceName);

    // Wait for approval
    _approvalCompleter = Completer<bool>();
    final approved = await _approvalCompleter!.future;

    if (approved) {
      _isConnectionApproved = true;
      response.statusCode = 200;
      response.headers.contentType = ContentType.json;
      response.write(jsonEncode({
        'success': true,
        'approved': true,
        'files': files
            .map((f) => {
                  'id': f.id,
                  'name': f.name,
                  'size': f.size,
                  'type': f.fileType.toString().split('.').last,
                })
            .toList(),
      }));
    } else {
      response.statusCode = 403;
      response.write(jsonEncode({'error': 'Connection denied by sender'}));
    }
    await response.close();
  }

  // Called by UI to approve/deny connection
  void approveConnection(bool approved) {
    if (_approvalCompleter != null && !_approvalCompleter!.isCompleted) {
      _approvalCompleter!.complete(approved);
      onConnectionResponse?.call(approved);
    }
  }

  Future<void> _handleHandshake(
      HttpRequest request, HttpResponse response) async {
    final requestToken = request.headers.value('X-Token');

    if (requestToken != token) {
      response.statusCode = 401;
      response.write(jsonEncode({'error': 'Invalid token'}));
      await response.close();
      return;
    }

    if (!_isConnectionApproved) {
      response.statusCode = 403;
      response.write(jsonEncode({'error': 'Connection not approved'}));
      await response.close();
      return;
    }

    response.statusCode = 200;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode({
      'success': true,
      'files': files
          .map((f) => {
                'id': f.id,
                'name': f.name,
                'size': f.size,
                'type': f.fileType.toString().split('.').last,
              })
          .toList(),
    }));
    await response.close();
  }

  Future<void> _handleFilesList(
      HttpRequest request, HttpResponse response) async {
    final requestToken = request.headers.value('X-Token');

    if (requestToken != token) {
      response.statusCode = 401;
      response.write(jsonEncode({'error': 'Invalid token'}));
      await response.close();
      return;
    }

    response.statusCode = 200;
    response.headers.contentType = ContentType.json;
    response.write(jsonEncode({
      'files': files.map((f) => f.toJson()).toList(),
    }));
    await response.close();
  }

  Future<void> _handleUpload(HttpRequest request, HttpResponse response) async {
    if (_isCancelled) {
      response.statusCode = 503;
      response.write(jsonEncode({'error': 'Transfer cancelled'}));
      await response.close();
      return;
    }

    final requestToken = request.headers.value('X-Token');
    final fileIndex =
        int.tryParse(request.headers.value('X-File-Index') ?? '0') ?? 0;

    if (requestToken != token) {
      response.statusCode = 401;
      response.write(jsonEncode({'error': 'Invalid token'}));
      await response.close();
      return;
    }

    if (fileIndex < 0 || fileIndex >= files.length) {
      response.statusCode = 400;
      response.write(jsonEncode({'error': 'Invalid file index'}));
      await response.close();
      return;
    }

    _currentFileIndex = fileIndex;
    final file = files[fileIndex];

    // Notify UI that a new file has started
    onFileStart?.call(fileIndex);

    try {
      response.statusCode = 200;
      response.headers.contentType = ContentType.binary;
      response.headers.add('Content-Length', file.size.toString());
      response.headers.add('X-File-Name', file.name);
      response.headers.add('X-File-Size', file.size.toString());

      final fileStream = file.readAsStream();
      var bytesSent = 0;

      await for (final chunk in fileStream) {
        if (_isCancelled) {
          throw Exception('Transfer cancelled');
        }

        response.add(chunk);
        bytesSent += chunk.length;

        onProgress(file.id, bytesSent);

        // Flush periodically to avoid memory buildup
        if (bytesSent % (256 * 1024) == 0) {
          await response.flush();
        }
      }

      await response.close();

      if (!_isCancelled) {
        onComplete(file.id);
      }
    } catch (e) {
      onError(file.id, e.toString());
      if (!response.headers.chunkedTransferEncoding) {
        response.statusCode = 500;
        response.write(jsonEncode({'error': e.toString()}));
      }
      await response.close();
    }
  }

  Future<void> _handleCancel(HttpRequest request, HttpResponse response) async {
    final requestToken = request.headers.value('X-Token');

    if (requestToken != token) {
      response.statusCode = 401;
      response.write(jsonEncode({'error': 'Invalid token'}));
      await response.close();
      return;
    }

    _isCancelled = true;
    _currentResponse?.close();

    response.statusCode = 200;
    response.write(jsonEncode({'success': true}));
    await response.close();

    onCancelled();
  }
}

class TransferClient {
  final ConnectionInfo connectionInfo;
  final String saveDirectory;
  final Function(String fileId, int bytesReceived, int totalBytes) onProgress;
  final Function(String fileId, String path) onComplete;
  final Function(String fileId, String error) onError;
  final Function() onCancelled;

  bool _isCancelled = false;
  HttpClient? _client;
  HttpClientRequest? _currentRequest;
  File? _currentFile;

  TransferClient({
    required this.connectionInfo,
    required this.saveDirectory,
    required this.onProgress,
    required this.onComplete,
    required this.onError,
    required this.onCancelled,
  });

  bool get isCancelled => _isCancelled;

  Future<bool> handshake() async {
    try {
      final uri = connectionInfo.httpUri.replace(path: '/handshake');
      final response = await http.get(
        uri,
        headers: {'X-Token': connectionInfo.token},
      ).timeout(const Duration(seconds: AppConstants.connectionTimeout));

      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getFileList() async {
    try {
      final uri = connectionInfo.httpUri.replace(path: '/files');
      final response = await http.get(
        uri,
        headers: {'X-Token': connectionInfo.token},
      ).timeout(const Duration(seconds: AppConstants.connectionTimeout));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return List<Map<String, dynamic>>.from(data['files']);
      }
      throw Exception('Failed to get file list: ${response.statusCode}');
    } catch (e) {
      throw Exception('Failed to get file list: $e');
    }
  }

  Future<void> downloadFile(
    Map<String, dynamic> fileInfo,
    int fileIndex,
    int totalFiles,
  ) async {
    if (_isCancelled) {
      throw Exception('Transfer cancelled');
    }

    final fileId = fileInfo['id'] as String;
    final fileName = Utils.sanitizeFileName(fileInfo['name'] as String);
    final fileSize = fileInfo['size'] as int;

    // Ensure unique file name
    final uniqueFileName = Utils.getUniqueFileName(saveDirectory, fileName);
    final filePath = '$saveDirectory/$uniqueFileName';

    _currentFile = File(filePath);

    try {
      final uri = connectionInfo.httpUri.replace(path: '/upload');

      _client = HttpClient();
      _client!.connectionTimeout =
          const Duration(seconds: AppConstants.connectionTimeout);

      _currentRequest = await _client!.getUrl(uri);
      _currentRequest!.headers.add('X-Token', connectionInfo.token);
      _currentRequest!.headers.add('X-File-Index', fileIndex.toString());
      _currentRequest!.headers.add('X-File-Count', totalFiles.toString());

      final response = await _currentRequest!.close();

      if (response.statusCode != 200) {
        throw Exception('Download failed: ${response.statusCode}');
      }

      final sink = _currentFile!.openWrite();
      var bytesReceived = 0;

      await for (final chunk in response) {
        if (_isCancelled) {
          sink.close();
          await _cleanupPartialFile();
          throw Exception('Transfer cancelled');
        }

        sink.add(chunk);
        bytesReceived += chunk.length;
        onProgress(fileId, bytesReceived, fileSize);
      }

      await sink.close();
      _client?.close();

      if (!_isCancelled) {
        onComplete(fileId, filePath);
      }
    } catch (e) {
      await _cleanupPartialFile();
      _client?.close();

      if (!_isCancelled) {
        onError(fileId, e.toString());
      }
      rethrow;
    }
  }

  Future<void> cancel() async {
    _isCancelled = true;
    _currentRequest?.close();
    await _cleanupPartialFile();

    // Notify server
    try {
      final uri = connectionInfo.httpUri.replace(path: '/cancel');
      await http.get(
        uri,
        headers: {'X-Token': connectionInfo.token},
      ).timeout(const Duration(seconds: 5));
    } catch (e) {
      // Ignore errors during cancellation
    }

    onCancelled();
  }

  Future<void> _cleanupPartialFile() async {
    if (_currentFile != null && await _currentFile!.exists()) {
      try {
        await _currentFile!.delete();
      } catch (e) {
        // Ignore cleanup errors
      }
    }
  }
}
