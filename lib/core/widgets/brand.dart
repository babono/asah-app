import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Square seal with the brand's character (YUME: 夢), like a hanko stamp.
/// Nothing for brands without one.
class BrandSeal extends StatelessWidget {
  const BrandSeal({super.key, this.size = 52});
  final double size;

  @override
  Widget build(BuildContext context) {
    final seal = AppColors.palette.seal;
    if (seal == null) return const SizedBox.shrink();
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.background,
          border: Border.all(color: AppColors.primary),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(seal, style: AppTheme.display(fontSize: size * 0.54, color: AppColors.primary, height: 1)),
      ),
    );
  }
}

/// Seigaiha (青海波) waves behind the top of a screen, in thin brand lines
/// that fade out downwards. Nothing for brands without the pattern.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({super.key, this.height = 600, this.opacity = 0.16});
  final double height;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    if (!AppColors.palette.pattern) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Color(0x8CFFFFFF), Color(0x00FFFFFF)],
              stops: [0, 0.45, 1],
            ).createShader(r),
            child: Opacity(
              opacity: opacity,
              child: CustomPaint(painter: _SeigaihaPainter(AppColors.primary, AppColors.background)),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeigaihaPainter extends CustomPainter {
  _SeigaihaPainter(this.line, this.ground);
  final Color line;
  final Color ground;

  static const _w = 48.0, _h = 24.0;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = ground;
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.clipRect(Offset.zero & size);
    // Rows are painted top to bottom so each row's scales overlap the one above.
    for (var row = 0; row * _h / 2 <= size.height + _h; row++) {
      final y = row * _h / 2;
      final shift = row.isOdd ? _w / 2 : 0.0;
      for (var x = -_w + shift; x <= size.width + _w; x += _w) {
        final c = Offset(x, y);
        canvas.drawCircle(c, 23, fill);
        for (final r in const [23.0, 17.0, 11.0, 5.0]) {
          canvas.drawCircle(c, r, stroke);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SeigaihaPainter old) => old.line != line || old.ground != ground;
}
