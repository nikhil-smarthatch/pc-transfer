import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../core/constants.dart';
import '../../shared/models/transfer_file.dart';
import '../../shared/providers/transfer_provider.dart';
import '../../shared/providers/settings_provider.dart';

class QrDisplayScreen extends ConsumerStatefulWidget {
  final String ip;
  final int port;
  final String token;
  final List<TransferFile> files;

  const QrDisplayScreen({
    super.key,
    required this.ip,
    required this.port,
    required this.token,
    required this.files,
  });

  @override
  ConsumerState<QrDisplayScreen> createState() => _QrDisplayScreenState();
}

class _QrDisplayScreenState extends ConsumerState<QrDisplayScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  void _showConnectionRequest(String deviceName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.devices, color: AppColors.primary),
            const SizedBox(width: 8),
            const Text('Connection Request'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '"$deviceName" wants to connect and receive files.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.folder, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Text('${widget.files.length} files to send'),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              ref
                  .read(transferServerProvider.notifier)
                  .approveConnection(false);
              Navigator.of(context).pop();
            },
            child: const Text('Deny'),
          ),
          ElevatedButton(
            onPressed: () {
              ref.read(transferServerProvider.notifier).approveConnection(true);
              Navigator.of(context).pop();
              // Navigate to progress screen after approval
              if (mounted) {
                context.pushReplacement('/send/progress', extra: {
                  'files': widget.files,
                  'serverInfo': {
                    'ip': widget.ip,
                    'port': widget.port,
                    'token': widget.token
                  },
                });
              }
            },
            child: const Text('Approve'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deviceNameAsync = ref.watch(deviceNameProvider);

    // Watch for connection requests
    ref.listen(transferServerProvider, (previous, current) {
      if (current.hasConnectionRequest &&
          current.pendingDeviceName != null &&
          current.pendingDeviceName != previous?.pendingDeviceName) {
        _showConnectionRequest(current.pendingDeviceName!);
      }
    });

    final qrData = Utils.encodeConnectionInfo(
      widget.ip,
      widget.port,
      widget.token,
      deviceNameAsync.value ?? 'AirBridge Device',
    );

    return WillPopScope(
      onWillPop: () async {
        // Stop server when going back
        await ref.read(transferServerProvider.notifier).stopServer();
        return true;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Ready to Send'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () async {
              await ref.read(transferServerProvider.notifier).stopServer();
              if (context.mounted) context.go('/');
            },
          ),
        ),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // QR Code with animated border
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      return Transform.scale(
                        scale: _pulseAnimation.value,
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: AppColors.primary.withOpacity(0.3),
                              width: 4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.primary.withOpacity(0.2),
                                blurRadius: 30,
                                spreadRadius: 5,
                              ),
                            ],
                          ),
                          child: QrImageView(
                            data: qrData,
                            version: QrVersions.auto,
                            size: 240,
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.black,
                            errorCorrectionLevel: QrErrorCorrectLevel.H,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 32),

                  // Status indicator
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                                AppColors.primary),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Waiting for receiver...',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Instructions
                  Text(
                    'Scan this QR code with another device\nto receive these files',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),

                  // Connection details
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      children: [
                        _buildDetailRow('IP Address', widget.ip),
                        const Divider(height: 16),
                        _buildDetailRow('Port', widget.port.toString()),
                        const Divider(height: 16),
                        _buildDetailRow('Token', widget.token),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Files summary
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.folder_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${widget.files.length} file${widget.files.length != 1 ? 's' : ''}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                _formatTotalSize(),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurface
                                      .withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
          ),
        ),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  String _formatTotalSize() {
    final total = widget.files.fold<int>(0, (sum, f) => sum + f.size);
    if (total < 1024) return '$total B';
    if (total < 1024 * 1024) return '${(total / 1024).toStringAsFixed(1)} KB';
    return '${(total / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
