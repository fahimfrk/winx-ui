import 'package:flutter/material.dart';
import '../../models/app_info.dart';
import '../../wp81/widgets/metro_controls.dart';
import '../../wp81/wp81_palette.dart';

/// WP8.1 Battery Saver Panorama (overview, usage, history curve).
class BatteryApp extends StatelessWidget {
  final WP81Palette palette;
  final SystemStatus status;

  const BatteryApp({super.key, required this.palette, required this.status});

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return MetroPanorama(
      title: 'battery saver',
      sections: const ['overview', 'usage', 'history'],
      palette: p,
      children: [
        ListView(
          children: [
            Text(
              '${status.batteryLevel}%',
              style: TextStyle(fontFamily: 'SegoeUI', fontSize: 64, fontWeight: FontWeight.w300, color: p.accent),
            ),
            Text(
              status.isCharging ? 'Charging' : 'Estimated time remaining: ~14 hours',
              style: TextStyle(fontFamily: 'SegoeUI', fontSize: 18, color: p.foreground),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              color: p.chrome,
              child: Text(
                'Battery Saver helps conserve power when your battery runs low by limiting background activity.',
                style: TextStyle(fontFamily: 'SegoeUI', fontSize: 14, color: p.onChrome),
              ),
            ),
          ],
        ),
        ListView(
          children: [
            _usageRow('Screen & Launcher', 0.42, p),
            _usageRow('Internet Explorer', 0.24, p),
            _usageRow('Music (Zune)', 0.16, p),
            _usageRow('Messaging', 0.10, p),
            _usageRow('Weather & News', 0.08, p),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              width: double.infinity,
              child: CustomPaint(
                painter: _BatteryCurvePainter(accent: p.accent, level: status.batteryLevel),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Last 24 hours discharge curve',
              style: TextStyle(fontFamily: 'SegoeUI', fontSize: 14, color: p.foregroundSubtle),
            ),
          ],
        ),
      ],
    );
  }

  Widget _usageRow(String name, double pct, WP81Palette p) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(name, style: TextStyle(fontSize: 17, color: p.foreground)),
              const Spacer(),
              Text('${(pct * 100).round()}%', style: TextStyle(fontSize: 15, color: p.foregroundSubtle)),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: pct,
            minHeight: 6,
            backgroundColor: p.inactive,
            valueColor: AlwaysStoppedAnimation<Color>(p.accent),
          ),
        ],
      ),
    );
  }
}

class _BatteryCurvePainter extends CustomPainter {
  final Color accent;
  final int level;
  _BatteryCurvePainter({required this.accent, required this.level});

  @override
  void paint(Canvas canvas, Size size) {
    final pts = [1.0, 0.96, 0.91, 0.88, 0.85, level / 100.0];
    final path = Path();
    for (int i = 0; i < pts.length; i++) {
      final x = (i / (pts.length - 1)) * size.width;
      final y = size.height - pts[i] * (size.height - 20) - 10;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = accent
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(_BatteryCurvePainter old) => old.level != level;
}
