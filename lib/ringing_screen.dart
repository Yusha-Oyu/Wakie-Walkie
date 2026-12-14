import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Full-screen "walk to dismiss" alarm screen.
///
/// Red and shaking while ringing, a progress ring that fills as you walk,
/// then green with "Good morning" when the step goal is reached. It closes
/// itself shortly after that.
class RingingScreen extends StatefulWidget {
  /// Big clock text, e.g. "6:30".
  final String timeLabel;

  /// Small text after the time, e.g. "am". Optional.
  final String? periodLabel;

  /// Steps needed to turn the alarm off.
  final int goal;

  /// Live steps walked since the alarm started.
  final ValueListenable<int> steps;

  /// Shows a "+1 step" button in debug builds only, for testing on the emulator.
  final VoidCallback? onDebugStep;

  const RingingScreen({
    super.key,
    required this.timeLabel,
    this.periodLabel,
    required this.goal,
    required this.steps,
    this.onDebugStep,
  });

  @override
  State<RingingScreen> createState() => _RingingScreenState();
}

class _RingingScreenState extends State<RingingScreen>
    with SingleTickerProviderStateMixin {
  static const Color _ink = Color(0xFFE8EDF3);
  static const Color _mute = Color(0xFF93A1B3);
  static const Color _hot = Color(0xFFFF6B4A);
  static const Color _ok = Color(0xFF8FE3A1);
  static const Color _track = Color(0xFF2A3544);
  static const Color _ringTop = Color(0xFF3A1710);
  static const Color _ringBottom = Color(0xFF160B08);
  static const Color _doneTop = Color(0xFF123222);
  static const Color _doneBottom = Color(0xFF0B1A13);

  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  )..repeat();

  int _lastSteps = 0;
  bool _done = false;
  Timer? _closeTimer;

  @override
  void initState() {
    super.initState();
    _lastSteps = widget.steps.value;
    widget.steps.addListener(_onSteps);
  }

  @override
  void dispose() {
    widget.steps.removeListener(_onSteps);
    _closeTimer?.cancel();
    _shake.dispose();
    super.dispose();
  }

  void _onSteps() {
    final s = widget.steps.value;
    if (s > _lastSteps) HapticFeedback.lightImpact();
    _lastSteps = s;

    if (!_done && s >= widget.goal && mounted) {
      setState(() => _done = true);
      _shake
        ..stop()
        ..value = 0;
      HapticFeedback.heavyImpact();
      _closeTimer = Timer(const Duration(milliseconds: 1800), () {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _done ? _ok : _hot;

    return PopScope(
      canPop: _done, // the back button can't dismiss a ringing alarm
      child: Scaffold(
        body: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _done ? [_doneTop, _doneBottom] : [_ringTop, _ringBottom],
            ),
          ),
          child: SafeArea(
            child: SizedBox.expand(
              child: ValueListenableBuilder<int>(
                valueListenable: widget.steps,
                builder: (context, steps, _) {
                  final shown = steps.clamp(0, widget.goal);
                  final left = widget.goal - shown;

                  return Column(
                    children: [
                      const Spacer(flex: 2),

                      // Clock + label, shaking while ringing
                      AnimatedBuilder(
                        animation: _shake,
                        builder: (context, child) => Transform.rotate(
                          angle: _done
                              ? 0
                              : math.sin(_shake.value * 2 * math.pi) * 0.04,
                          child: child,
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Text(
                                  widget.timeLabel,
                                  style: const TextStyle(
                                    fontSize: 88,
                                    height: 1,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -3,
                                    color: _ink,
                                  ),
                                ),
                                if (widget.periodLabel != null) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    widget.periodLabel!,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w600,
                                      color: _mute,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 300),
                              child: Text(
                                _done ? 'Good morning' : 'Wake up! Walk to stop',
                                key: ValueKey(_done),
                                style: const TextStyle(fontSize: 18, color: _mute),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const Spacer(),

                      // Progress ring with step count
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: shown / widget.goal),
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        builder: (context, p, _) => SizedBox(
                          width: 240,
                          height: 240,
                          child: CustomPaint(
                            painter: _RingPainter(
                              progress: p,
                              color: accent,
                              track: _track,
                            ),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '$shown',
                                    style: const TextStyle(
                                      fontSize: 72,
                                      height: 1,
                                      fontWeight: FontWeight.w800,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'of ${widget.goal} steps',
                                    style: const TextStyle(fontSize: 16, color: _mute),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const Spacer(),

                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 32),
                        child: Text(
                          _done
                              ? 'Alarm off. You are officially out of bed.'
                              : left == 1
                                  ? '1 step to go.'
                                  : '$left steps to go.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 17, color: _ink),
                        ),
                      ),

                      if (kDebugMode && widget.onDebugStep != null && !_done)
                        TextButton(
                          onPressed: widget.onDebugStep,
                          child: const Text(
                            '+1 step (debug)',
                            style: TextStyle(color: _mute),
                          ),
                        ),

                      const Spacer(flex: 2),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color track;

  _RingPainter({required this.progress, required this.color, required this.track});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 18.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;

    canvas.drawArc(rect, 0, 2 * math.pi, false, paint);

    if (progress > 0) {
      paint
        ..color = color
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, paint);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress || old.color != color;
}