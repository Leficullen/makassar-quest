import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/material.dart';

class MobileFrame extends StatelessWidget {
  const MobileFrame({required this.child, this.isWeb, super.key});

  final Widget child;

  @visibleForTesting
  final bool? isWeb;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    if (!(isWeb ?? kIsWeb) || media.size.width <= 500) return child;

    return ColoredBox(
      color: const Color(0xFF0F172A),
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(40),
            boxShadow: const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 40,
                spreadRadius: 4,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SizedBox(
              width: 390,
              height: 844,
              child: LayoutBuilder(
                builder: (context, constraints) => MediaQuery(
                  data: media.copyWith(
                    size: Size(constraints.maxWidth, constraints.maxHeight),
                    padding: EdgeInsets.zero,
                    viewPadding: EdgeInsets.zero,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
