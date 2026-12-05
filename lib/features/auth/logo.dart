import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// The ASAH mark: the gold gem from the app icon (assets/brand/asah-icon.svg),
/// without the icon's green square so it sits on any background.
class AsahMark extends StatelessWidget {
  const AsahMark({super.key, this.size = 44});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset('assets/brand/asah_mark.png', width: size, height: size, filterQuality: FilterQuality.medium);
  }
}

class AsahWordmark extends StatelessWidget {
  const AsahWordmark({super.key, this.light = true});
  final bool light;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const AsahMark(),
        const SizedBox(width: 10),
        Text('ASAH',
            style: TextStyle(
                fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: 2.2, color: light ? Colors.white : AppColors.text)),
      ],
    );
  }
}
