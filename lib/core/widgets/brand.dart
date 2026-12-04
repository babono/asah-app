import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Square seal with the brand's character, like a hanko stamp: YUME 夢 in a
/// single gold line, Bandar Nelayan 渔 in a double frame (bone plate, navy
/// line). Nothing for brands without one.
class BrandSeal extends StatelessWidget {
  const BrandSeal({super.key, this.size = 52});
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = AppColors.palette;
    final seal = p.seal;
    if (seal == null) return const SizedBox.shrink();
    if (p.sealDouble) {
      return ExcludeSemantics(
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(color: AppColors.onPrimary, borderRadius: BorderRadius.circular(6)),
          child: Container(
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.primary),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(seal, style: AppTheme.display(fontSize: size * 0.5, color: AppColors.primary, height: 1)),
          ),
        ),
      );
    }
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
  const BrandBackdrop({super.key, this.height = 600});
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = AppColors.palette;
    if (p.pattern != BrandPattern.seigaiha) return const SizedBox.shrink();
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
              opacity: p.patternOpacity,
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

/// Brand-colored band behind a header (Bandar Nelayan's navy harbour). It
/// stops [overhang] above the bottom so the last row of [child] (stat tiles)
/// half overlaps the page. Carries the ripple pattern and light status bar
/// icons. Without a band, just [child].
class BrandBand extends StatelessWidget {
  const BrandBand({super.key, required this.child, this.overhang = 64});
  final Widget child;
  final double overhang;

  @override
  Widget build(BuildContext context) {
    final p = AppColors.palette;
    if (!p.band) return child;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Stack(
        children: [
          Positioned.fill(
            bottom: overhang,
            child: ColoredBox(
              color: AppColors.primary,
              child: p.pattern == BrandPattern.ripple
                  ? IgnorePointer(
                      child: ShaderMask(
                        // Ripples fade in from the left.
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (r) => const LinearGradient(
                          colors: [Color(0x40FFFFFF), Colors.white],
                        ).createShader(r),
                        child: Opacity(
                          opacity: p.patternOpacity,
                          child: CustomPaint(painter: _RipplePainter(AppColors.onPrimary)),
                        ),
                      ),
                    )
                  : null,
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Shuiwen (水纹): two wavy lines per 40x16 tile.
class _RipplePainter extends CustomPainter {
  _RipplePainter(this.line);
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1;
    canvas.clipRect(Offset.zero & size);
    for (var top = 0.0; top < size.height + 16; top += 16) {
      for (final y in [top + 5, top + 13]) {
        final path = Path()..moveTo(0, y);
        for (var x = 0.0; x < size.width + 40; x += 40) {
          path
            ..quadraticBezierTo(x + 10, y - 6, x + 20, y)
            ..quadraticBezierTo(x + 30, y + 6, x + 40, y);
        }
        canvas.drawPath(path, stroke);
      }
    }
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.line != line;
}
