import 'package:flutter/widgets.dart';

/// Rebuilds only when [selector]'s value actually changes.
///
/// The console drives everything from one `ChangeNotifier` that fires from ~38
/// call sites. Wrapping the whole tree in a single `AnimatedBuilder` meant a
/// streaming reply rebuilt the app bar, nav bar and background gradient once
/// per token. This narrows a subtree to the slice of state it really reads.
///
/// [selector] must return a value with sensible equality — a record, a scalar,
/// or an immutable object. Returning a mutable list defeats the comparison.
class StateSelector<T> extends StatefulWidget {
  const StateSelector({
    super.key,
    required this.listenable,
    required this.selector,
    required this.builder,
  });

  final Listenable listenable;
  final T Function() selector;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<StateSelector<T>> createState() => _StateSelectorState<T>();
}

class _StateSelectorState<T> extends State<StateSelector<T>> {
  late T _value = widget.selector();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onNotified);
  }

  @override
  void didUpdateWidget(covariant StateSelector<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onNotified);
      widget.listenable.addListener(_onNotified);
    }
    _value = widget.selector();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onNotified);
    super.dispose();
  }

  void _onNotified() {
    final next = widget.selector();
    if (next == _value) return;
    setState(() => _value = next);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
