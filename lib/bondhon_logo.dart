import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Bondhon logo: a bold "B" inside a pink-purple circle, with two interlocking
/// rings (the "bond" / knot) behind it. Built from plain widgets, no image assets.
class BondhonLogo extends StatelessWidget {
  final double size;
  const BondhonLogo({super.key, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final ring = size * 0.52;
    final border = size * 0.055;
    Widget ringW(Color c) => Container(
          width: ring,
          height: ring,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: c, width: border)),
        );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        Container(
          width: size,
          height: size,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: [bondhonPink, bondhonPurple], begin: Alignment.topLeft, end: Alignment.bottomRight)),
        ),
        // two interlocking rings = people bonded together
        Positioned(left: size * 0.17, bottom: size * 0.13, child: ringW(Colors.white.withValues(alpha: 0.55))),
        Positioned(right: size * 0.17, bottom: size * 0.13, child: ringW(Colors.white.withValues(alpha: 0.55))),
        Padding(
          padding: EdgeInsets.only(bottom: size * 0.08),
          child: Text('B', style: TextStyle(color: Colors.white, fontSize: size * 0.58, fontWeight: FontWeight.w900, height: 1)),
        ),
      ]),
    );
  }
}

/// Logo + "Bondhon" + tagline, used on splash and login.
class BondhonBrand extends StatelessWidget {
  final double logoSize;
  final bool showTagline;
  const BondhonBrand({super.key, this.logoSize = 96, this.showTagline = true});

  @override
  Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [
        BondhonLogo(size: logoSize),
        const SizedBox(height: 10),
        ShaderMask(
          shaderCallback: (r) => bondhonGradient.createShader(r),
          child: Text('Bondhon', style: TextStyle(color: Colors.white, fontSize: logoSize * 0.38, fontWeight: FontWeight.w800)),
        ),
        if (showTagline) Text('Sobai Ek Sathe', style: TextStyle(color: Theme.of(context).hintColor, fontSize: 15, letterSpacing: 0.5)),
      ]);
}

/// Pink-purple gradient button (login / sign up).
class GradientButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget child;
  const GradientButton({super.key, required this.onPressed, required this.child});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Opacity(
      opacity: enabled ? 1 : 0.6,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(gradient: bondhonGradient, borderRadius: BorderRadius.circular(12)),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onPressed,
            child: Container(
              height: 48,
              alignment: Alignment.center,
              child: DefaultTextStyle(style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700), child: child),
            ),
          ),
        ),
      ),
    );
  }
}
