import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../shared/haptics.dart';

enum Appearance { system, light, dark, amoled }

final preferences = EpochPreferences();
const backupJob = 'epoch.backups.daily';

class _Signal extends ChangeNotifier {
  void fire() => notifyListeners();
}

class EpochPreferences extends ChangeNotifier {
  late final _store = SharedPreferencesAsync();
  final _themeSignal = _Signal();
  final _gymSignal = _Signal();
  Listenable get themeListenable => _themeSignal;
  Listenable get gymListenable => _gymSignal;

  Appearance mode = Appearance.system;
  int accent = 0xff6750a4;
  bool dynamicColors = false;
  bool widgetWallpaper = true;
  bool lock = false;
  bool advancedGym = false;
  bool dailyBackups = false;

  Future<void> setWidgetWallpaper(bool value) async {
    await _store.setBool('widgetWallpaper', value);
    widgetWallpaper = value;
    notifyListeners();
  }

  Future<void> setAdvancedGym(bool value) async {
    await _store.setBool('advancedGym', value);
    if (advancedGym != value) {
      advancedGym = value;
      _gymSignal.fire();
      notifyListeners();
    }
  }

  Future<void> load({bool background = false}) async {
    final data = await _store.getAll();
    dailyBackups = data[backupJob] != null;
    mode = Appearance.values.byName(data['appearance'] as String? ?? 'system');
    accent = data['accent'] as int? ?? accent;
    dynamicColors = data['dynamic'] as bool? ?? false;
    widgetWallpaper = data['widgetWallpaper'] as bool? ?? true;
    AppHaptics.level = HapticLevel.values.byName(
      data['feedback'] as String? ?? 'standard',
    );
    lock = data['lock'] as bool? ?? false;
    advancedGym = data['advancedGym'] as bool? ?? false;
    if (lock && !background) await _secure(true);
  }

  Future<void> _secure(bool value) async {
    if (Platform.isAndroid) {
      await const MethodChannel(
        'epoch/storage',
      ).invokeMethod<void>('secureWindow', value);
    }
  }

  Future<void> setLock(bool value) async {
    await _store.setBool('lock', value);
    lock = value;
    notifyListeners();
    await _secure(value);
  }

  Future<void> customize({
    Appearance? appearance,
    int? color,
    bool? dynamicMode,
    HapticLevel? feedback,
  }) async {
    final themeChanged =
        (appearance != null && appearance != mode) ||
        (color != null && color != accent) ||
        (dynamicMode != null && dynamicMode != dynamicColors);
    final writes = <Future<void>>[];
    if (appearance != null && appearance != mode) {
      mode = appearance;
      writes.add(_store.setString('appearance', mode.name));
    }
    if (color != null && color != accent) {
      accent = color;
      writes.add(_store.setInt('accent', accent));
    }
    if (dynamicMode != null && dynamicMode != dynamicColors) {
      dynamicColors = dynamicMode;
      writes.add(_store.setBool('dynamic', dynamicColors));
    }
    if (feedback != null && feedback != AppHaptics.level) {
      AppHaptics.level = feedback;
      writes.add(_store.setString('feedback', AppHaptics.level.name));
    }
    if (themeChanged) _themeSignal.fire();
    notifyListeners();
    AppHaptics.select();
    if (writes.isNotEmpty) await Future.wait(writes);
  }
}

Future<bool> verifyOwner() async {
  try {
    return await LocalAuthentication().authenticate(
      localizedReason: 'Verify your identity to access Epoch',
      persistAcrossBackgrounding: true,
    );
  } catch (_) {
    return false;
  }
}

class LockGate extends StatefulWidget {
  const LockGate({
    super.key,
    required this.child,
    this.authenticate = verifyOwner,
  });
  final Future<bool> Function() authenticate;
  final Widget child;
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  bool locked = preferences.lock;
  bool busy = false;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unlock();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (preferences.lock &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.hidden)) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => locked = true);
    }
  }

  Future<void> unlock() async {
    if (busy) return;
    setState(() => busy = true);
    final success = await widget.authenticate();
    if (!mounted) return;
    setState(() {
      busy = false;
      failed = !success;
      locked =
          !success ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused ||
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden;
    });
  }

  @override
  Widget build(BuildContext context) {
    final block = locked && preferences.lock;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: block,
          child: Offstage(
            offstage: block,
            child: TickerMode(enabled: !block, child: widget.child),
          ),
        ),
        if (block)
          Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 16,
                children: [
                  Icon(
                    Icons.lock_rounded,
                    size: 56,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  Text(
                    'Epoch is locked',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  if (failed) const Text('Verification failed or cancelled.'),
                  FilledButton.icon(
                    onPressed: busy ? null : unlock,
                    icon: const Icon(Icons.fingerprint),
                    label: const Text('Unlock'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
