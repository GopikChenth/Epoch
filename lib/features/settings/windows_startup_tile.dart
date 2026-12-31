import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class WindowsStartupTile extends StatefulWidget {
  const WindowsStartupTile({super.key});

  @override
  State<WindowsStartupTile> createState() => _WindowsStartupTileState();
}

class _WindowsStartupTileState extends State<WindowsStartupTile> {
  static const _channel = MethodChannel('epoch/windows_startup');
  bool? enabled;
  bool busy = false;
  bool failed = false;
  late final AppLifecycleListener listener;

  @override
  void initState() {
    super.initState();
    listener = AppLifecycleListener(onResume: _refresh);
    _refresh();
  }

  @override
  void dispose() {
    listener.dispose();
    super.dispose();
  }

  Future<void> _refresh([bool? requested]) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final method = requested == null
          ? 'get'
          : requested
          ? 'enable'
          : 'disable';
      final value = await _channel.invokeMethod<bool>(method);
      if (!mounted) return;
      enabled = value;
      failed = value == null || (requested != null && value != requested);
    } on PlatformException {
      failed = true;
    } on MissingPluginException {
      failed = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return ListTile(
        leading: const Icon(Icons.power_settings_new_rounded),
        title: const Text('Run at startup'),
        subtitle: const Text('Couldn’t verify the Windows startup setting.'),
        trailing: TextButton(
          onPressed: busy ? null : _refresh,
          child: const Text('Retry'),
        ),
      );
    }
    return SwitchListTile(
      secondary: const Icon(Icons.power_settings_new_rounded),
      title: const Text('Run at startup'),
      subtitle: const Text('Open Epoch when you sign in to Windows.'),
      value: enabled ?? false,
      onChanged: busy || enabled == null ? null : _refresh,
    );
  }
}
