import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/card_designs.dart';

/// Standard ISO/IEC 7810 ID-1 credit card aspect ratio (85.60 × 53.98 mm).
const double kCardAspectRatio = 1.586;

/// Draws a crisp, stylized vector credit-card mockup from a [CardDesign].
/// Contains no real card images, bank logos, card numbers, or expiry dates.
class CardMockup extends StatelessWidget {
  const CardMockup({
    super.key,
    required this.design,
    required this.width,
    this.onDarkSurface = false,
  });

  final CardDesign design;
  final double width;
  final bool onDarkSurface;

  @override
  Widget build(BuildContext context) {
    final height = width / kCardAspectRatio;
    final radius = math.max(4.0, height * 0.14);
    final showShadow = width >= 36;
    return SizedBox(
      width: width,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: showShadow
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: onDarkSurface ? 0.35 : 0.18,
                    ),
                    blurRadius: math.max(3.0, width * 0.08),
                    offset: Offset(0, math.max(1.0, height * 0.06)),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: CustomPaint(
            painter: _CardMockupPainter(design: design, radius: radius),
          ),
        ),
      ),
    );
  }
}

class _CardMockupPainter extends CustomPainter {
  const _CardMockupPainter({required this.design, required this.radius});

  final CardDesign design;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;
    final primary = Color(design.primary);
    final secondary = Color(design.secondary);
    final accent = Color(design.accent);

    // 1. Base gradient.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [primary, secondary],
        ).createShader(rect),
    );

    // 2. Soft ambient glow in the top-right quadrant.
    final glowPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0.75, -0.65),
        radius: 1.05,
        colors: [
          accent.withValues(alpha: design.light ? 0.22 : 0.28),
          accent.withValues(alpha: 0),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, glowPaint);

    // 3. Abstract geometric motif.
    _paintMotif(canvas, size, accent);

    // 4. Finish sheen overlay.
    _paintFinish(canvas, size);

    // 5. Minimal EMV chip (gold or brushed silver).
    final chipW = w * 0.16;
    final chipH = h * 0.19;
    final chipLeft = w * 0.11;
    final chipTop = h * 0.41;
    final chipRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(chipLeft, chipTop, chipW, chipH),
      Radius.circular(math.max(1.2, chipH * 0.22)),
    );
    final chipColors = design.goldChip
        ? const [Color(0xFFF3D58D), Color(0xFFC59B38), Color(0xFFEBD07C)]
        : const [Color(0xFFE5E7EB), Color(0xFF9CA3AF), Color(0xFFD1D5DB)];
    canvas.drawRRect(
      chipRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: chipColors,
        ).createShader(chipRect.outerRect),
    );
    if (w >= 34) {
      final linePaint = Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.5, w * 0.01);
      canvas.drawLine(
        Offset(chipLeft + chipW * 0.34, chipTop),
        Offset(chipLeft + chipW * 0.34, chipTop + chipH),
        linePaint,
      );
      canvas.drawLine(
        Offset(chipLeft + chipW * 0.66, chipTop),
        Offset(chipLeft + chipW * 0.66, chipTop + chipH),
        linePaint,
      );
      canvas.drawLine(
        Offset(chipLeft, chipTop + chipH * 0.5),
        Offset(chipLeft + chipW * 0.34, chipTop + chipH * 0.5),
        linePaint,
      );
      canvas.drawLine(
        Offset(chipLeft + chipW * 0.66, chipTop + chipH * 0.5),
        Offset(chipLeft + chipW, chipTop + chipH * 0.5),
        linePaint,
      );
    }

    // 6. Contactless arcs beside the chip.
    if (w >= 38) {
      final wavePaint = Paint()
        ..color = (design.light ? Colors.black : Colors.white).withValues(
          alpha: 0.45,
        )
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = math.max(0.8, w * 0.018);
      final origin = Offset(chipLeft + chipW + w * 0.04, chipTop + chipH * 0.5);
      for (var i = 1; i <= 3; i++) {
        final r = w * 0.022 * i;
        canvas.drawArc(
          Rect.fromCircle(center: origin, radius: r),
          -0.8,
          1.6,
          false,
          wavePaint,
        );
      }
    }

    // 7. Abstract corner emblem (two subtle overlapping discs on bottom-right).
    if (w >= 32) {
      final cr = h * 0.095;
      final cy = h * 0.78;
      final cx = w * 0.80;
      canvas.drawCircle(
        Offset(cx, cy),
        cr,
        Paint()..color = accent.withValues(alpha: design.light ? 0.55 : 0.75),
      );
      canvas.drawCircle(
        Offset(cx + cr * 1.15, cy),
        cr,
        Paint()
          ..color = (design.light ? const Color(0xFF334155) : Colors.white)
              .withValues(alpha: 0.55),
      );
    }

    // 8. Top-left minimal accent pill (suggests card header without text).
    if (w >= 40) {
      final pill = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.11, h * 0.16, w * 0.24, math.max(2.0, h * 0.065)),
        Radius.circular(h * 0.04),
      );
      canvas.drawRRect(
        pill,
        Paint()
          ..color = (design.light ? Colors.black : Colors.white).withValues(
            alpha: 0.55,
          ),
      );
    }

    // 9. Crisp hairline border so light, dark, and red cards always separate.
    final rimRect = RRect.fromRectAndRadius(
      rect.deflate(0.5),
      Radius.circular(radius),
    );
    canvas.drawRRect(
      rimRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = (design.light ? Colors.black : Colors.white).withValues(
          alpha: design.light ? 0.16 : 0.24,
        ),
    );
  }

  void _paintMotif(Canvas canvas, Size size, Color accent) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()..color = accent.withValues(alpha: design.light ? 0.14 : 0.18);
    final stroke = Paint()
      ..color = accent.withValues(alpha: design.light ? 0.24 : 0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.8, w * 0.022);

    switch (design.motif) {
      case CardMotif.none:
        break;
      case CardMotif.waves:
        final p1 = Path()
          ..moveTo(0, h * 0.72)
          ..quadraticBezierTo(w * 0.35, h * 0.45, w * 0.72, h * 0.68)
          ..quadraticBezierTo(w * 0.9, h * 0.8, w, h * 0.58)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(p1, fill);
        final p2 = Path()
          ..moveTo(w * 0.2, h)
          ..quadraticBezierTo(w * 0.55, h * 0.32, w, h * 0.22);
        canvas.drawPath(p2, stroke);
      case CardMotif.grid:
        final thin = Paint()
          ..color = accent.withValues(alpha: design.light ? 0.14 : 0.12)
          ..strokeWidth = math.max(0.5, w * 0.008);
        for (var i = 1; i < 6; i++) {
          final x = w * (i / 6);
          canvas.drawLine(Offset(x, 0), Offset(x, h), thin);
        }
        for (var j = 1; j < 4; j++) {
          final y = h * (j / 4);
          canvas.drawLine(Offset(0, y), Offset(w, y), thin);
        }
      case CardMotif.prism:
        final tri1 = Path()
          ..moveTo(w * 0.45, h)
          ..lineTo(w * 0.78, h * 0.1)
          ..lineTo(w, h * 0.52)
          ..lineTo(w, h)
          ..close();
        final tri2 = Path()
          ..moveTo(w * 0.6, h * 0.15)
          ..lineTo(w, 0)
          ..lineTo(w, h * 0.68)
          ..close();
        canvas.drawPath(tri1, fill);
        canvas.drawPath(
          tri2,
          Paint()..color = accent.withValues(alpha: design.light ? 0.1 : 0.12),
        );
      case CardMotif.arcs:
        for (var i = 0; i < 3; i++) {
          canvas.drawCircle(
            Offset(w * 0.92, h * 0.25),
            w * (0.24 + i * 0.14),
            stroke,
          );
        }
      case CardMotif.rays:
        final origin = Offset(w * 0.85, h * 0.18);
        final rayPaint = Paint()
          ..color = accent.withValues(alpha: design.light ? 0.18 : 0.22)
          ..strokeWidth = math.max(0.7, w * 0.014);
        for (var i = 0; i < 7; i++) {
          final angle = math.pi * (0.55 + i * 0.11);
          canvas.drawLine(
            origin,
            origin + Offset(math.cos(angle) * w, math.sin(angle) * w),
            rayPaint,
          );
        }
      case CardMotif.bars:
        for (var i = 0; i < 4; i++) {
          final left = w * (0.54 + i * 0.105);
          canvas.drawRect(
            Rect.fromLTWH(left, h * (0.12 + i * 0.06), w * 0.055, h * 0.9),
            Paint()
              ..color = accent.withValues(
                alpha: (design.light ? 0.12 : 0.16) + i * 0.03,
              ),
          );
        }
      case CardMotif.dots:
        final dotPaint = Paint()
          ..color = accent.withValues(alpha: design.light ? 0.2 : 0.24);
        for (var row = 0; row < 4; row++) {
          for (var col = 0; col < 4; col++) {
            canvas.drawCircle(
              Offset(w * (0.58 + col * 0.1), h * (0.2 + row * 0.18)),
              math.max(1.0, w * (0.014 + (row + col) * 0.002)),
              dotPaint,
            );
          }
        }
      case CardMotif.diagonal:
        final band = Path()
          ..moveTo(w * 0.42, h)
          ..lineTo(w * 0.72, 0)
          ..lineTo(w * 0.9, 0)
          ..lineTo(w * 0.6, h)
          ..close();
        canvas.drawPath(band, fill);
        canvas.drawLine(Offset(w * 0.56, h), Offset(w * 0.86, 0), stroke);
      case CardMotif.rings:
        canvas.drawCircle(Offset(w * 0.78, h * 0.36), h * 0.32, stroke);
        canvas.drawCircle(Offset(w * 0.86, h * 0.46), h * 0.24, fill);
      case CardMotif.horizon:
        canvas.drawRect(Rect.fromLTWH(0, h * 0.64, w, h * 0.36), fill);
        canvas.drawCircle(
          Offset(w * 0.76, h * 0.48),
          h * 0.17,
          Paint()..color = accent.withValues(alpha: design.light ? 0.22 : 0.3),
        );
      case CardMotif.chevron:
        final p = Path()
          ..moveTo(w * 0.54, 0)
          ..lineTo(w * 0.78, h * 0.5)
          ..lineTo(w * 0.54, h)
          ..lineTo(w * 0.72, h)
          ..lineTo(w * 0.96, h * 0.5)
          ..lineTo(w * 0.72, 0)
          ..close();
        canvas.drawPath(p, fill);
      case CardMotif.spark:
        final cx = w * 0.78;
        final cy = h * 0.3;
        final r = h * 0.26;
        final star = Path()
          ..moveTo(cx, cy - r)
          ..quadraticBezierTo(cx, cy, cx + r, cy)
          ..quadraticBezierTo(cx, cy, cx, cy + r)
          ..quadraticBezierTo(cx, cy, cx - r, cy)
          ..quadraticBezierTo(cx, cy, cx, cy - r)
          ..close();
        canvas.drawPath(star, fill);
        canvas.drawCircle(Offset(w * 0.62, h * 0.44), r * 0.22, fill);
    }
  }

  void _paintFinish(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    switch (design.finish) {
      case CardFinish.matte:
        // Subtle vertical vignette for a soft matte card feel.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: design.light ? 0.12 : 0.06),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.14),
              ],
            ).createShader(rect),
        );
      case CardFinish.metal:
        // Brushed diagonal metallic sheen.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: const Alignment(-1, -0.6),
              end: const Alignment(1, 0.6),
              stops: const [0.0, 0.32, 0.48, 0.66, 1.0],
              colors: [
                Colors.white.withValues(alpha: 0.0),
                Colors.white.withValues(alpha: design.light ? 0.28 : 0.16),
                Colors.white.withValues(alpha: 0.04),
                Colors.white.withValues(alpha: design.light ? 0.18 : 0.1),
                Colors.black.withValues(alpha: 0.18),
              ],
            ).createShader(rect),
        );
      case CardFinish.gloss:
        // Clean diagonal specular band.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              stops: const [0.0, 0.44, 0.56, 1.0],
              colors: [
                Colors.white.withValues(alpha: 0.16),
                Colors.white.withValues(alpha: 0.03),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.12),
              ],
            ).createShader(rect),
        );
      case CardFinish.holo:
        // Subtle iridescent sweep across the face.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: const Alignment(-1, 0.8),
              end: const Alignment(1, -0.8),
              colors: [
                const Color(0xFF38BDF8).withValues(alpha: 0.14),
                const Color(0xFFE879F9).withValues(alpha: 0.14),
                const Color(0xFFFDE047).withValues(alpha: 0.12),
                const Color(0xFF34D399).withValues(alpha: 0.12),
              ],
            ).createShader(rect),
        );
      case CardFinish.obsidian:
        // Deep stealth sheen with sharp central lift.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.2, -0.4),
              radius: 1.1,
              colors: [
                Colors.white.withValues(alpha: 0.12),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.28),
              ],
            ).createShader(rect),
        );
      case CardFinish.gradient:
        // Soft top-edge highlight.
        canvas.drawRect(
          rect,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: 0.12),
                Colors.transparent,
              ],
            ).createShader(rect),
        );
    }
  }

  @override
  bool shouldRepaint(_CardMockupPainter old) =>
      old.design.id != design.id || old.radius != radius;
}
