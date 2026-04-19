import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';
import '../../core/theme.dart';
import '../../core/constants.dart';
import '../../shared/providers/settings_provider.dart';
import '../../shared/services/storage_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _deviceNameController = TextEditingController();
  bool _isEditingDeviceName = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = ref.read(settingsProvider);
    if (mounted) {
      setState(() {
        _deviceNameController.text = settings.deviceName;
      });
    }
  }

  @override
  void dispose() {
    _deviceNameController.dispose();
    super.dispose();
  }

  Future<void> _pickSaveDirectory() async {
    String? result;

    if (Platform.isAndroid) {
      result = await FilePicker.platform.getDirectoryPath();
    } else if (Platform.isIOS) {
      // iOS uses app documents directory, managed by system
      result = await StorageService.getSaveDirectory();
    } else {
      // Desktop platforms
      result = await FilePicker.platform.getDirectoryPath();
    }

    if (result != null) {
      await ref.read(settingsProvider.notifier).setSaveDirectory(result);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save location updated')),
        );
      }
    }
  }

  Future<void> _saveDeviceName() async {
    final name = _deviceNameController.text.trim();
    if (name.isNotEmpty && name.length <= 32) {
      await ref.read(settingsProvider.notifier).setDeviceName(name);
      setState(() => _isEditingDeviceName = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Device name updated')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: settingsAsync.isLoading
          ? const Center(child: CircularProgressIndicator())
          : settingsAsync.error != null
              ? Center(child: Text('Error: ${settingsAsync.error}'))
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // App info section
                    _buildSectionHeader('About'),
                    Card(
                      child: ListTile(
                        leading: Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                AppColors.primary,
                                AppColors.primaryLight
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.wifi_tethering,
                            color: Colors.white,
                          ),
                        ),
                        title: const Text(AppConstants.appName),
                        subtitle: Text('Version ${AppConstants.appVersion}'),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Device settings
                    _buildSectionHeader('Device'),
                    Card(
                      child: Column(
                        children: [
                          if (_isEditingDeviceName)
                            ListTile(
                              leading: const Icon(Icons.computer),
                              title: TextField(
                                controller: _deviceNameController,
                                decoration: const InputDecoration(
                                  labelText: 'Device Name',
                                  hintText: 'Enter device name',
                                  counterText: 'Max 32 characters',
                                ),
                                maxLength: 32,
                                textCapitalization: TextCapitalization.words,
                                autofocus: true,
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.close,
                                        color: Colors.red),
                                    onPressed: () {
                                      setState(() {
                                        _isEditingDeviceName = false;
                                        _deviceNameController.text =
                                            settingsAsync.deviceName;
                                      });
                                    },
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.check,
                                        color: AppColors.success),
                                    onPressed: _saveDeviceName,
                                  ),
                                ],
                              ),
                            )
                          else
                            ListTile(
                              leading: const Icon(Icons.computer),
                              title: const Text('Device Name'),
                              subtitle: Text(settingsAsync.deviceName),
                              trailing: IconButton(
                                icon: const Icon(Icons.edit),
                                onPressed: () =>
                                    setState(() => _isEditingDeviceName = true),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Save location
                    _buildSectionHeader('Storage'),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.folder_outlined),
                            title: const Text('Save Location'),
                            subtitle: Text(
                              settingsAsync.saveDirectory,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: TextButton(
                              onPressed: _pickSaveDirectory,
                              child: const Text('Change'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Transfer settings
                    _buildSectionHeader('Transfer'),
                    Card(
                      child: Column(
                        children: [
                          SwitchListTile(
                            secondary: const Icon(Icons.notifications_outlined),
                            title: const Text('Notifications'),
                            subtitle: const Text(
                                'Show notifications on transfer complete'),
                            value: settingsAsync.showNotifications,
                            onChanged: (value) async {
                              await ref
                                  .read(settingsProvider.notifier)
                                  .setShowNotifications(value);
                            },
                          ),
                          const Divider(height: 1),
                          SwitchListTile(
                            secondary: const Icon(Icons.check_circle_outline),
                            title: const Text('Auto-accept Transfers'),
                            subtitle: const Text(
                                'Automatically accept incoming files'),
                            value: settingsAsync.autoAccept,
                            onChanged: (value) async {
                              await ref
                                  .read(settingsProvider.notifier)
                                  .setAutoAccept(value);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Network settings
                    _buildSectionHeader('Network'),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.settings_ethernet),
                            title: const Text('Port Range'),
                            subtitle: Text(
                                '${AppConstants.minPort}-${AppConstants.maxPort}'),
                            trailing: const Icon(Icons.info_outline,
                                color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Support
                    _buildSectionHeader('Support'),
                    Card(
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.help_outline),
                            title: const Text('How to Use'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () => _showHelpDialog(context),
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.bug_report_outlined),
                            title: const Text('Report Issue'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              // Launch issue tracker or email
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Report Issue'),
                                  content: const Text(
                                    'Please report issues on GitHub:\n\n'
                                    'github.com/yourusername/airbridge/issues',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('OK'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          const Divider(height: 1),
                          ListTile(
                            leading: const Icon(Icons.privacy_tip_outlined),
                            title: const Text('Privacy Policy'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Privacy Policy'),
                                  content: const Text(
                                    'AirBridge respects your privacy.\n\n'
                                    '• All transfers happen directly between devices on your local network\n'
                                    '• No data is uploaded to any server\n'
                                    '• File metadata is only shared with the intended recipient\n'
                                    '• Camera access is only used for QR code scanning',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('OK'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).colorScheme.primary,
          letterSpacing: 1,
        ),
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('How to Use AirBridge'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: const [
              Text(
                'Sending Files',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 8),
              Text('1. Tap "Send" on the home screen'),
              Text('2. Select the files you want to share'),
              Text('3. A QR code will be generated'),
              Text('4. Show this QR code to the receiver'),
              SizedBox(height: 16),
              Text(
                'Receiving Files',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 8),
              Text('1. Tap "Receive" on the home screen'),
              Text('2. Tap "Scan QR" and point at sender\'s QR code'),
              Text('3. Wait for the transfer to complete'),
              SizedBox(height: 16),
              Text(
                'Requirements',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              SizedBox(height: 8),
              Text('• Both devices must be on the same WiFi network'),
              Text('• For best results, use a 5GHz WiFi connection'),
              Text('• Large files may take longer to transfer'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }
}
