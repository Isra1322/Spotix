import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Displays [text] statically if it fits within the available width, or
/// scrolls horizontally to reveal the full text once every 30 seconds.
class PeriodicMarqueeText extends StatefulWidget {
  const PeriodicMarqueeText({
    super.key,
    required this.text,
    required this.style,
  });

  final String text;
  final TextStyle style;

  @override
  State<PeriodicMarqueeText> createState() => _PeriodicMarqueeTextState();
}

class _PeriodicMarqueeTextState extends State<PeriodicMarqueeText> {
  final ScrollController _scrollController = ScrollController();

  Timer? _startTimer;
  Timer? _pauseTimer;
  Timer? _periodicTimer;
  bool _isAnimating = false;
  double _lastMaxWidth = 0;
  bool _overflows = false;

  @override
  void didUpdateWidget(covariant PeriodicMarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.text != widget.text || oldWidget.style != widget.style) {
      _resetAndSchedule();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    _scrollController.dispose();
    super.dispose();
  }

  void _cancelTimers() {
    _startTimer?.cancel();
    _pauseTimer?.cancel();
    _periodicTimer?.cancel();
    _startTimer = null;
    _pauseTimer = null;
    _periodicTimer = null;
  }

  void _resetAndSchedule() {
    _cancelTimers();
    _isAnimating = false;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }

    if (!_overflows) return;

    _startTimer = Timer(const Duration(seconds: 2), () {
      _runScrollCycle();
      _periodicTimer = Timer.periodic(
        const Duration(seconds: 30),
        (_) => _runScrollCycle(),
      );
    });
  }

  Future<void> _runScrollCycle() async {
    if (!mounted || !_overflows || _isAnimating) return;
    if (!_scrollController.hasClients) return;

    final maxExtent = _scrollController.position.maxScrollExtent;
    if (maxExtent <= 0) return;

    _isAnimating = true;
    try {
      final forwardMs = (maxExtent * 22).round().clamp(2000, 8000);
      await _scrollController.animateTo(
        maxExtent,
        duration: Duration(milliseconds: forwardMs),
        curve: Curves.easeInOut,
      );

      if (!mounted) return;
      final completer = Completer<void>();
      _pauseTimer?.cancel();
      _pauseTimer = Timer(const Duration(seconds: 2), () {
        if (!completer.isCompleted) completer.complete();
      });
      await completer.future;

      if (!mounted || !_scrollController.hasClients) return;
      await _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOut,
      );
    } catch (_) {
      // Ignore animation interruptions on dispose/track change
    } finally {
      _isAnimating = false;
    }
  }

  bool _measureOverflow(double maxWidth, TextScaler textScaler) {
    final painter = TextPainter(
      text: TextSpan(text: widget.text, style: widget.style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    return painter.width > maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final nextOverflows = _measureOverflow(maxWidth, textScaler);

        if (nextOverflows != _overflows ||
            (maxWidth - _lastMaxWidth).abs() > 1.0) {
          _lastMaxWidth = maxWidth;
          _overflows = nextOverflows;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _resetAndSchedule();
          });
        }

        if (!nextOverflows) {
          return Text(
            widget.text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: widget.style,
          );
        }

        return SingleChildScrollView(
          controller: _scrollController,
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Text(
            widget.text,
            maxLines: 1,
            style: widget.style,
          ),
        );
      },
    );
  }
}
