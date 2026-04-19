import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../shared/models/connection_info.dart';
import '../../shared/services/storage_service.dart';

class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  bool _isScanning = true;
  bool _torchOn = false;
  bool _hasError = false;
  String? _errorMessage;

  void _onDetect(BarcodeCapture capture) {
    if (!_isScanning) return;

    final List<Barcode> barcodes = capture.barcodes;

    for (final barcode in barcodes) {
      final String? rawValue = barcode.rawValue;
      if (rawValue != null && rawValue.isNotEmpty) {
        _processQrCode(rawValue);
        break;
      }
    }
  }

  void _processQrCode(String data) async {
    final connectionInfo = Utils.decodeConnectionInfo(data);

    if (connectionInfo == null) {
      setState(() {
        _hasError = true;
        _errorMessage = 'Invalid QR code format';
      });
      return;
    }

    final info = ConnectionInfo.fromJson(connectionInfo);

    if (!info.isValid) {
      setState(() {
        _hasError = true;
        _errorMessage = 'Invalid connection information';
      });
      return;
    }

    // Stop scanning
    setState(() => _isScanning = false);

    // Show connecting dialog
    if (mounted) {
      _showConnectingDialog();
    }

    // Attempt connection with 30 second timeout
    try {
      final result = await _requestConnection(info);

      if (mounted) {
        Navigator.of(context).pop(); // Close connecting dialog

        if (result['approved'] == true) {
          // Connection approved - navigate to file list
          context.pushReplacement('/receive/files', extra: {
            'connectionInfo': info,
            'fileList': result['files'],
          });
        } else {
          // Connection denied
          setState(() {
            _hasError = true;
            _errorMessage = 'Connection denied by sender';
            _isScanning = true;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // Close connecting dialog
        setState(() {
          _hasError = true;
          _errorMessage = 'Connection failed: $e';
          _isScanning = true;
        });
      }
    }
  }

  Future<Map<String, dynamic>> _requestConnection(ConnectionInfo info) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 30);

    try {
      final request = await client.get(
        info.ip,
        info.port,
        '/connect',
      );
      request.headers.add('X-Token', info.token);
      request.headers
          .add('X-Device-Name', await StorageService.getDeviceName());

      final response = await request.close();
      final body = await response.transform(utf8.decoder).join();
      final data = jsonDecode(body);

      client.close();
      return data;
    } catch (e) {
      client.close();
      rethrow;
    }
  }

  void _showConnectingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Connecting...'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Requesting connection from sender...',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Waiting for approval',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  void _showManualEntryDialog() {
    final ipController = TextEditingController();
    final portController = TextEditingController();
    final tokenController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Enter Connection Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ipController,
                decoration: const InputDecoration(
                  labelText: 'IP Address',
                  hintText: '192.168.1.100',
                  prefixIcon: Icon(Icons.computer),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: portController,
                decoration: const InputDecoration(
                  labelText: 'Port',
                  hintText: '8080',
                  prefixIcon: Icon(Icons.settings_ethernet),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tokenController,
                decoration: const InputDecoration(
                  labelText: 'Token',
                  hintText: 'ABC123',
                  prefixIcon: Icon(Icons.vpn_key),
                ),
                textCapitalization: TextCapitalization.characters,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final ip = ipController.text.trim();
              final port = int.tryParse(portController.text.trim()) ?? 0;
              final token = tokenController.text.trim();

              if (ip.isNotEmpty && port > 0 && token.isNotEmpty) {
                Navigator.of(context).pop();

                context.pushReplacement('/receive/progress', extra: {
                  'connectionInfo': {
                    'ip': ip,
                    'port': port,
                    'token': token,
                    'device': 'Manual Entry',
                  },
                });
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Please fill in all fields')),
                );
              }
            },
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan QR Code'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
        actions: [
          // Torch toggle
          IconButton(
            icon: Icon(_torchOn ? Icons.flash_on : Icons.flash_off),
            onPressed: () {
              setState(() => _torchOn = !_torchOn);
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Camera preview
          Expanded(
            flex: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_isScanning)
                  MobileScanner(
                    onDetect: _onDetect,
                    overlay: Container(
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.primary,
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      margin: const EdgeInsets.all(40),
                    ),
                  )
                else
                  Container(
                    color: Colors.black,
                    child: const Center(
                      child: CircularProgressIndicator(),
                    ),
                  ),

                // Scan frame overlay
                if (_isScanning)
                  Center(
                    child: Container(
                      width: 250,
                      height: 250,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: AppColors.primary,
                          width: 3,
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.qr_code_scanner,
                            size: 64,
                            color: Colors.white.withOpacity(0.5),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Align QR code within frame',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                // Error message
                if (_hasError)
                  Positioned(
                    top: 20,
                    left: 20,
                    right: 20,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error, color: Colors.white),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _errorMessage ?? 'Error scanning QR code',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => setState(() => _hasError = false),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Bottom panel with instructions
          Expanded(
            flex: 2,
            child: Container(
              padding: const EdgeInsets.all(24),
              color: Theme.of(context).colorScheme.surface,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Scan the QR code from the sender\'s device',
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Manual entry button
                      OutlinedButton.icon(
                        onPressed: _showManualEntryDialog,
                        icon: const Icon(Icons.keyboard),
                        label: const Text('Manual Entry'),
                      ),
                      // Gallery scan button (if needed)
                      if (!Platform.isIOS)
                        OutlinedButton.icon(
                          onPressed: () {
                            // Implement gallery QR scanning
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Gallery scan coming soon'),
                              ),
                            );
                          },
                          icon: const Icon(Icons.photo_library),
                          label: const Text('From Gallery'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
