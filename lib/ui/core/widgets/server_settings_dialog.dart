import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../providers/core_providers.dart';

/// Dialog allowing runtime inspection and override of the DRF backend URL.
class ServerSettingsDialog extends ConsumerStatefulWidget {
  const ServerSettingsDialog({super.key});

  @override
  ConsumerState<ServerSettingsDialog> createState() =>
      _ServerSettingsDialogState();
}

class _ServerSettingsDialogState extends ConsumerState<ServerSettingsDialog> {
  late final TextEditingController _controller;
  bool _isTesting = false;
  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(serverUrlProvider));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _testConnection() async {
    setState(() {
      _isTesting = true;
      _statusMessage = null;
      _isError = false;
    });
    final normalized = ApiClient.normalizeBaseUrl(_controller.text);
    final dio = ApiClient.createDio(normalized);
    try {
      final resp = await dio.get<Map<String, dynamic>>('/health/');
      final count = resp.data?['online_channels'] ?? 0;
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _isError = false;
        _statusMessage = 'Connected! $count online channels available.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTesting = false;
        _isError = true;
        _statusMessage = 'Connection failed: $e';
      });
    }
  }

  Future<void> _save() async {
    await ref.read(serverUrlProvider.notifier).setServerUrl(_controller.text);
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _reset() async {
    await ref.read(serverUrlProvider.notifier).resetToDefault();
    if (mounted) {
      _controller.text = AppConfig.defaultApiBaseUrl;
      setState(() {
        _statusMessage = 'Reset to default (${AppConfig.defaultApiBaseUrl})';
        _isError = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Backend Server URL'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Use http://10.0.2.2:8000/api for Android emulator, or your PC LAN IP (e.g. http://192.168.1.50:8000/api) on a physical device.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(
                labelText: 'API Base URL',
                hintText: 'http://10.0.2.2:8000/api',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _isTesting ? null : _testConnection,
                  icon: _isTesting
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.network_check_rounded, size: 18),
                  label: const Text('Test'),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _isTesting ? null : _reset,
                  child: const Text('Reset Default'),
                ),
              ],
            ),
            if (_statusMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _statusMessage!,
                style: TextStyle(
                  fontSize: 12,
                  color: _isError
                      ? Theme.of(context).colorScheme.error
                      : Colors.greenAccent,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isTesting ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}
