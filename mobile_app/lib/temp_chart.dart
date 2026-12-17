import 'dart:math' as math;
import 'package:flutter/material.dart';

// live temperature line chart with dashed limit threshold line
class TempChartCard extends StatelessWidget {
  final List<double> history;
  final int limitC;
  final bool alarmOn;
  final String Function(double) formatTempShort;

  const TempChartCard({
    super.key,
    required this.history,
    required this.limitC,
    required this.alarmOn,
    required this.formatTempShort,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final lineColor = alarmOn ? Colors.redAccent : cs.primary;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: cs.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.show_chart, color: lineColor, size: 20),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Live Temperature Graph',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.red.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Limit ${formatTempShort(limitC.toDouble())}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.red.shade600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 125,
              width: double.infinity,
              child: history.length < 2
                  ? Center(
                      child: Text(
                        'Waiting for 1-second temperature readings...',
                        style: TextStyle(fontSize: 12.5, color: cs.onSurfaceVariant),
                      ),
                    )
                  : CustomPaint(
                      painter: _TempChartPainter(
                        history: history,
                        limitC: limitC.toDouble(),
                        lineColor: lineColor,
                        gridColor: cs.outlineVariant.withValues(alpha: 0.5),
                        textColor: cs.onSurfaceVariant,
                        formatTempShort: formatTempShort,
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TempChartPainter extends CustomPainter {
  final List<double> history;
  final double limitC;
  final Color lineColor;
  final Color gridColor;
  final Color textColor;
  final String Function(double) formatTempShort;

  _TempChartPainter({
    required this.history,
    required this.limitC,
    required this.lineColor,
    required this.gridColor,
    required this.textColor,
    required this.formatTempShort,
  });

  @override
  void paint(Canvas canvas, Size size) {
    double minVal = limitC;
    double maxVal = limitC;
    for (final v in history) {
      minVal = math.min(minVal, v);
      maxVal = math.max(maxVal, v);
    }
    minVal -= 2.0;
    maxVal += 2.0;
    final range = math.max(4.0, maxVal - minVal);

    const leftPad = 42.0;
    const rightPad = 10.0;
    const topPad = 8.0;
    const bottomPad = 8.0;
    final chartW = size.width - leftPad - rightPad;
    final chartH = size.height - topPad - bottomPad;

    double yFor(double temp) {
      final norm = (temp - minVal) / range;
      return topPad + chartH * (1.0 - norm);
    }

    // draw 3 horizontal reference grid lines with labels
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (final val in [minVal, (minVal + maxVal) / 2, maxVal]) {
      final y = yFor(val);
      canvas.drawLine(Offset(leftPad, y), Offset(leftPad + chartW, y), gridPaint);
      _drawLabel(canvas, formatTempShort(val), Offset(0, y - 7), textColor);
    }

    // draw dashed threshold line for temperature limit
    final limitY = yFor(limitC);
    final limitPaint = Paint()
      ..color = Colors.redAccent
      ..strokeWidth = 1.6;
    const dashW = 6.0;
    const gapW = 4.0;
    double x = leftPad;
    while (x < leftPad + chartW) {
      final xEnd = math.min(x + dashW, leftPad + chartW);
      canvas.drawLine(Offset(x, limitY), Offset(xEnd, limitY), limitPaint);
      x += dashW + gapW;
    }

    // build smooth temperature path and area fill
    final path = Path();
    final fillPath = Path();
    final stepX = chartW / (history.length - 1);

    for (int i = 0; i < history.length; i++) {
      final px = leftPad + i * stepX;
      final py = yFor(history[i]);
      if (i == 0) {
        path.moveTo(px, py);
        fillPath.moveTo(px, topPad + chartH);
        fillPath.lineTo(px, py);
      } else {
        path.lineTo(px, py);
        fillPath.lineTo(px, py);
      }
    }

    final lastX = leftPad + (history.length - 1) * stepX;
    final lastY = yFor(history.last);
    fillPath.lineTo(lastX, topPad + chartH);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lineColor.withValues(alpha: 0.28), lineColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(leftPad, topPad, chartW, chartH));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..strokeWidth = 2.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, strokePaint);

    // highlight latest reading with a dot
    canvas.drawCircle(
      Offset(lastX, lastY),
      6,
      Paint()..color = lineColor.withValues(alpha: 0.25),
    );
    canvas.drawCircle(
      Offset(lastX, lastY),
      3.5,
      Paint()..color = lineColor,
    );
  }

  void _drawLabel(Canvas canvas, String text, Offset offset, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: 40);
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _TempChartPainter oldDelegate) => true;
}
