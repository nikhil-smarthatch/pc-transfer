import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme.dart';
import '../../core/constants.dart';
import '../../core/utils.dart';
import '../../shared/models/connection_info.dart';
import '../../shared/providers/transfer_provider.dart';

class ReceiveProgressScreen extends ConsumerStatefulWidget {
  final Map<String, dynamic>? connectionInfo;

  const ReceiveProgressScreen({
    super.key,
    this.connectionInfo,
  });

  @override
  ConsumerState<ReceiveProgressScreen> createState() =>
      _ReceiveProgressScreenState();
}

class _ReceiveProgressScreenState extends ConsumerState<ReceiveProgressScreen> {
  Timer? _timer;
  int _startTime = 0;
  double _speed = 0;
  int _lastBytes = 0;
  bool _hasStarted = false;

  @override
  void initState() {
    super.initState();
    _startTime = DateTime.now().millisecondsSinceEpoch;
    _connectAndStart();

    // Calculate speed
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final state = ref.read(transferClientProvider);
      final currentBytes =
          state.fileProgress.values.fold<int>(0, (a, b) => a + b);

      setState(() {
        _speed = (currentBytes - _lastBytes).toDouble();
        _lastBytes = currentBytes;
      });
    });
  }

  Future<void> _connectAndStart() async {
    if (widget.connectionInfo == null) {
      return;
    }

    final info = ConnectionInfo.fromJson(widget.connectionInfo!);

    await ref.read(transferClientProvider.notifier).connect(info);

    final state = ref.read(transferClientProvider);
    if (state.error == null && state.fileList != null) {
      setState(() => _hasStarted = true);
      // Start the actual transfer
      ref.read(transferClientProvider.notifier).startTransfer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _cancelTransfer() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Transfer?'),
        content: const Text(
            'This will stop receiving files. Already received files will be kept.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(transferClientProvider.notifier).cancel();
      if (context.mounted) {
        context.go('/');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(transferClientProvider);
    final theme = Theme.of(context);

    // Handle errors
    if (state.error != null && state.status != TransferStatus.cancelled) {
      return _buildErrorScreen(theme, state.error!);
    }

    // Handle completion
    if (state.status == TransferStatus.completed) {
      return _buildCompletedScreen(theme, state);
    }

    // Handle cancellation
    if (state.status == TransferStatus.cancelled) {
      return _buildCancelledScreen(theme);
    }

    // Connecting state
    if (state.isConnecting || !_hasStarted) {
      return _buildConnectingScreen(theme);
    }

    // Active transfer
    return WillPopScope(
      onWillPop: () async {
        await _cancelTransfer();
        return false;
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Receiving Files'),
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _cancelTransfer,
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                // Sender info
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.receiveAccent.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                        color: AppColors.receiveAccent.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.computer,
                        color: AppColors.receiveAccent,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'From',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface
                                    .withOpacity(0.6),
                              ),
                            ),
                            Text(
                              widget.connectionInfo?['device'] ??
                                  'Unknown Device',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Progress indicator
                CircularProgressIndicator(
                  value: state.totalProgress,
                  strokeWidth: 8,
                  backgroundColor: theme.colorScheme.surface,
                  valueColor:
                      AlwaysStoppedAnimation<Color>(AppColors.receiveAccent),
                ),
                const SizedBox(height: 32),

                // Progress text
                Text(
                  state.formattedProgress,
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.receiveAccent,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${state.currentFileIndex + 1} of ${state.fileList?.length ?? 0} files',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
                const SizedBox(height: 32),

                // Speed and time
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildInfoCard(
                      icon: Icons.speed,
                      label: 'Speed',
                      value: Utils.formatTransferSpeed(_speed),
                    ),
                    _buildInfoCard(
                      icon: Icons.timer,
                      label: 'Elapsed',
                      value: _formatElapsed(),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                // Current file
                if (state.fileList != null &&
                    state.currentFileIndex < state.fileList!.length)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Receiving',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              _getFileIcon(getFileTypeFromExtension(
                                  state.fileList![state.currentFileIndex]
                                      ['name'] as String)),
                              color: AppColors.receiveAccent,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    state.fileList![state.currentFileIndex]
                                        ['name'] as String,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${_formatFileProgress(state)} / ${Utils.formatFileSize(state.fileList![state.currentFileIndex]['size'] as int)}',
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                const Spacer(),

                // Cancel button
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _cancelTransfer,
                    icon: const Icon(Icons.cancel),
                    label: const Text('Cancel Transfer'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConnectingScreen(ThemeData theme) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Connecting...'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 24),
            Text(
              'Connecting to sender...',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            Text(
              widget.connectionInfo?['ip'] ?? '',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletedScreen(ThemeData theme, TransferClientState state) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppColors.success.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle,
                    size: 64,
                    color: AppColors.success,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Transfer Complete!',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Successfully received ${state.fileList?.length ?? 0} file${(state.fileList?.length ?? 0) != 1 ? 's' : ''}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
                if (state.completedFiles.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    'Saved to: ${state.completedFiles.first.split('/').sublist(0, state.completedFiles.first.split('/').length - 1).join('/')}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 48),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => context.go('/'),
                    child: const Text('Back to Home'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorScreen(ThemeData theme, String error) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: AppColors.error.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.error_outline,
                    size: 64,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 32),
                Text(
                  'Transfer Failed',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  error,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 48),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.pop(),
                        child: const Text('Try Again'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => context.go('/'),
                        child: const Text('Back to Home'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCancelledScreen(ThemeData theme) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.cancel_outlined,
                  size: 64,
                  color: theme.colorScheme.onSurface.withOpacity(0.5),
                ),
                const SizedBox(height: 24),
                Text(
                  'Transfer Cancelled',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 48),
                ElevatedButton(
                  onPressed: () => context.go('/'),
                  child: const Text('Back to Home'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoCard({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).dividerColor),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.receiveAccent, size: 24),
          const SizedBox(height: 8),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color:
                      Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }

  IconData _getFileIcon(FileType type) {
    switch (type) {
      case FileType.image:
        return Icons.image;
      case FileType.video:
        return Icons.video_file;
      case FileType.audio:
        return Icons.audio_file;
      case FileType.document:
        return Icons.description;
      case FileType.archive:
        return Icons.folder_zip;
      case FileType.code:
        return Icons.code;
      default:
        return Icons.insert_drive_file;
    }
  }

  String _formatElapsed() {
    final elapsed = (DateTime.now().millisecondsSinceEpoch - _startTime) / 1000;
    return Utils.formatDuration(Duration(seconds: elapsed.toInt()));
  }

  String _formatFileProgress(TransferClientState state) {
    if (state.fileList == null ||
        state.currentFileIndex >= state.fileList!.length) {
      return '0 B';
    }
    final fileId = state.fileList![state.currentFileIndex]['id'] as String;
    final bytes = state.fileProgress[fileId] ?? 0;
    return Utils.formatFileSize(bytes);
  }
}
