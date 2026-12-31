import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import 'common.dart';

/// Shows its children two in a row, with the same height in each row.
class Pairs extends StatelessWidget {
  const Pairs(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
        spacing: 12,
        children: [
          for (var i = 0; i < children.length; i += 2)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [for (final child in children.skip(i).take(2)) Expanded(child: child)],
              ),
            ),
        ],
      );
}

class StatCard extends StatelessWidget {
  const StatCard(this.icon, this.color, this.value, this.label, {super.key});

  final IconData icon;
  final Color color;
  final Object value;
  final String label;

  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconBox(icon, color),
                const SizedBox(width: 12),
                Text('$value', style: appText(fontSize: 24, fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 8),
            Text(label, style: TextStyle(color: Palette.of(context).muted, fontSize: 12)),
          ],
        ),
      );
}

/// A ring with a part for each kind, and the total in the middle.
class Donut extends StatelessWidget {
  const Donut(this.parts, {super.key});

  final List<(Color color, int count)> parts;

  @override
  Widget build(BuildContext context) => Center(
        child: CustomPaint(
          painter: _DonutPainter(parts, Palette.of(context).border),
          child: SizedBox.square(
            dimension: 150,
            child: Center(
              child: Text('${parts.fold(0, (sum, part) => sum + part.$2)}', style: appText(fontSize: 26, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      );
}

/// The color, the name and the number of one part of a chart.
class LegendRow extends StatelessWidget {
  const LegendRow(this.color, this.label, this.count, {super.key});

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(Icons.circle, size: 10, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(label)),
            Text('$count', style: appText(fontWeight: FontWeight.w700)),
          ],
        ),
      );
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts, this.empty);

  final List<(Color, int)> parts;
  final Color empty;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 22.0;
    final box = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = empty;
    final total = parts.fold(0, (sum, part) => sum + part.$2);
    if (total == 0) {
      canvas.drawOval(box, paint);
      return;
    }
    var start = -pi / 2;
    for (final (color, count) in parts) {
      final sweep = 2 * pi * count / total;
      canvas.drawArc(box, start, sweep, false, paint..color = color);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => old.parts != parts || old.empty != empty;
}
