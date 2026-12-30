part of 'gym_screen.dart';

final _rest = NotifierProvider<_Rest, DateTime?>(_Rest.new);

class _Rest extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;

  void start() => state = DateTime.now().add(const Duration(seconds: 90));
  void extend() => state = state?.add(const Duration(seconds: 30));
  void skip() => state = null;
}

class _RestBar extends ConsumerStatefulWidget {
  const _RestBar();
  @override
  ConsumerState<_RestBar> createState() => _RestBarState();
}

class _RestBarState extends ConsumerState<_RestBar> {
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final end = ref.watch(_rest);
    final actions = ref.read(_rest.notifier);
    final remaining =
        ((end?.difference(DateTime.now()).inMilliseconds ?? 0) / 1000).ceil();
    if (remaining <= 0) {
      timer?.cancel();
      timer = null;
      return TextButton.icon(
        onPressed: actions.start,
        icon: const Icon(Icons.timer_outlined),
        label: const Text('Rest 1:30'),
      );
    }
    timer ??= Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            "Rest ${remaining ~/ 60}:${(remaining % 60).toString().padLeft(2, '0')}",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          TextButton(onPressed: actions.extend, child: const Text('+30s')),
          TextButton(onPressed: actions.skip, child: const Text('Skip')),
        ],
      ),
    );
  }
}
