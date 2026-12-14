import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'alarm_page.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  // Same colors as RingingScreen
  static const Color _bgTop = Color(0xFF1B2433);
  static const Color _bgBottom = Color(0xFF0D1117);
  static const Color _panel = Color(0xFF1A222E);
  static const Color _line = Color(0xFF2A3544);
  static const Color _ink = Color(0xFFE8EDF3);
  static const Color _mute = Color(0xFF93A1B3);
  static const Color _hot = Color(0xFFFF6B4A);
  static const Color _ok = Color(0xFF8FE3A1);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [_bgTop, _bgBottom],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: [
                const Spacer(flex: 2),

                // Hero ring: a partly filled step ring with an alarm icon
                SizedBox(
                  width: 200,
                  height: 200,
                  child: CustomPaint(
                    painter: _HeroRingPainter(track: _line, color: _hot),
                    child: const Center(
                      child: Icon(Icons.directions_walk_rounded, size: 84, color: _ink),
                    ),
                  ),
                ),

                const SizedBox(height: 36),
                const Text(
                  'Wakie Walkie',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 44,
                    height: 1.05,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1.5,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  "The alarm that won't stop until you get up and walk.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, height: 1.4, color: _mute),
                ),

                const Spacer(),

                // How it works
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
                  decoration: BoxDecoration(
                    color: _panel,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _line),
                  ),
                  child: const Row(
                    children: [
                      _Step(icon: Icons.alarm_rounded, label: 'Set an alarm', color: _ink),
                      _Step(icon: Icons.notifications_active_rounded, label: 'It rings', color: _hot),
                      _Step(icon: Icons.check_circle_rounded, label: 'Walk to stop', color: _ok),
                    ],
                  ),
                ),

                const Spacer(),

                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _hot,
                      foregroundColor: const Color(0xFF1A0D08),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AlarmPage()),
                      );
                    },
                    child: const Text('Go to Alarm'),
                  ),
                ),

                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Step({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, size: 30, color: color),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF93A1B3)),
          ),
        ],
      ),
    );
  }
}

class _HeroRingPainter extends CustomPainter {
  final Color track;
  final Color color;

  _HeroRingPainter({required this.track, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint);

    paint
      ..color = color
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * 0.7, false, paint);
  }

  @override
  bool shouldRepaint(_HeroRingPainter old) => false;
}