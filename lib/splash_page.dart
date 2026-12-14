import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_page.dart';

/// Step ring fills up, the name fades in, then it fades to HomePage.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  // Same palette as HomePage and RingingScreen
  static const Color _bgTop = Color(0xFF1B2433);
  static const Color _bgBottom = Color(0xFF0D1117);
  static const Color _line = Color(0xFF2A3544);
  static const Color _ink = Color(0xFFE8EDF3);
  static const Color _mute = Color(0xFF93A1B3);
  static const Color _hot = Color(0xFFFF6B4A);

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  // Ring fills during the first 70%, text fades in during the second half
  late final Animation<double> _ring = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.0, 0.7, curve: Curves.easeInOutCubic),
  );
  late final Animation<double> _text = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.45, 0.85, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_goNext);
  }

  void _goNext() {
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => const HomePage(),
        transitionsBuilder: (_, animation, __, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 160,
                height: 160,
                child: CustomPaint(
                  painter: _SplashRingPainter(
                    progress: _ring.value,
                    track: _line,
                    color: _hot,
                  ),
                  child: const Center(
                    child: Icon(Icons.directions_walk_rounded, size: 68, color: _ink),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Opacity(
                opacity: _text.value,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - _text.value)),
                  child: const Column(
                    children: [
                      Text(
                        'Wakie Walkie',
                        style: TextStyle(
                          fontSize: 40,
                          height: 1.05,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.5,
                          color: _ink,
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Up and walking.',
                        style: TextStyle(fontSize: 16, color: _mute),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplashRingPainter extends CustomPainter {
  final double progress;
  final Color track;
  final Color color;

  _SplashRingPainter({required this.progress, required this.track, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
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
  bool shouldRepaint(_SplashRingPainter old) => old.progress != progress;
}