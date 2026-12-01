import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/clock.dart';
import 'dogs_providers.dart';

/// Tiene aggiornato [dogListNowProvider]: lo ricalcola quando l'app torna in
/// primo piano e alla mezzanotte locale, così età, scadenze e «oggi»
/// non restano fermi al giorno di apertura.
class NowRefresher extends ConsumerStatefulWidget {
  const NowRefresher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NowRefresher> createState() => _NowRefresherState();
}

class _NowRefresherState extends ConsumerState<NowRefresher>
    with WidgetsBindingObserver {
  Timer? _midnight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleMidnight();
  }

  @override
  void dispose() {
    _midnight?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
    }
  }

  void _refresh() {
    if (!mounted) {
      return;
    }
    ref.invalidate(dogListNowProvider);
    _scheduleMidnight();
  }

  void _scheduleMidnight() {
    _midnight?.cancel();
    final now = ref.read(clockProvider)();
    // Un secondo di margine: al risveglio siamo già nel giorno nuovo.
    final delay =
        nextLocalMidnight(now).difference(now) + const Duration(seconds: 1);
    _midnight = Timer(delay, _refresh);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
