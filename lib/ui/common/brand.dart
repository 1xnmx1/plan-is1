import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// Znak quad (bez tła), w wersji dla jasnego lub ciemnego motywu.
class QuadMark extends StatelessWidget {
  const QuadMark({super.key, this.size = 28});
  final double size;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return SvgPicture.asset(
      dark ? 'assets/brand/quad-mark-on-dark.svg' : 'assets/brand/quad-mark-on-light.svg',
      width: size,
      height: size,
      semanticsLabel: 'quad',
    );
  }
}

/// Znak słowny: zawsze „quad”, małymi literami, Unbounded 600.
class QuadWordmark extends StatelessWidget {
  const QuadWordmark({super.key, this.size = 22, this.withMark = true});
  final double size;
  final bool withMark;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      'quad',
      style: TextStyle(
        fontFamily: 'Unbounded',
        fontWeight: FontWeight.w600,
        fontSize: size,
        height: 1,
        letterSpacing: -0.03 * size,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
    if (!withMark) return text;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      QuadMark(size: size * 1.3),
      SizedBox(width: size * 0.4),
      text,
    ]);
  }
}

/// Wspólne: szerokość treści na dużych ekranach.
class Constrained extends StatelessWidget {
  const Constrained({super.key, required this.child, this.maxWidth = 720});
  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
      );
}

void showSnack(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
}
