import 'package:flutter/widgets.dart';

/// Wraps a scrollable list so content extends behind a translucent/floating
/// header (including custom wallpapers) and fades smoothly at the top edge via
/// [ShaderMask] (`BlendMode.dstIn`) with zero hard-cut clipping or white fog.
class TopFadeScrollContainer extends StatelessWidget {
  const TopFadeScrollContainer({
    super.key,
    required this.child,
    this.fadeHeight = 72.0,
  });

  final Widget child;
  final double fadeHeight;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (Rect bounds) {
        final double h = bounds.height;
        final double stop = h > 0 ? (fadeHeight / h).clamp(0.02, 0.28) : 0.08;
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const <Color>[
            Color(0x00000000),
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
          ],
          stops: <double>[0.0, stop, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
