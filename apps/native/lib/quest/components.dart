import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'api.dart';

const questMaroon = Color(0xff8b1e1e);
const questBrown = Color(0xff4a2b1a);
const questMuted = Color(0xff6f5646);
const questSurface = Color(0xfffbf6ed);
const questBorder = Color(0xffe8dac6);
const questCream = Color(0xfff3e6d3);
const questGold = Color(0xfff4b400);
const questBlue = Color(0xffe2edf7);

class QuestArt extends StatelessWidget {
  const QuestArt(this.name, {super.key, this.height, this.width});

  final String name;
  final double? height;
  final double? width;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/quest/$name.svg',
    height: height,
    width: width,
    fit: BoxFit.contain,
  );
}

class QuestStampArt extends StatelessWidget {
  const QuestStampArt({
    super.key,
    required this.category,
    this.size = 54,
    this.locked = false,
    this.isCoto = false,
  });

  final String? category;
  final double size;
  final bool locked;
  final bool isCoto;

  static String assetFor(
    String? category, {
    bool locked = false,
    bool isCoto = false,
  }) {
    if (locked) return 'stamp-terkunci';
    if (isCoto) return 'coto-stamp';
    return switch (category) {
      'CULINARY' => 'stamp-taste',
      'HERITAGE' || 'CULTURE' => 'stamp-heritage',
      'CRAFT' || 'SOUVENIR' => 'stamp-made-in',
      'HIDDEN_GEM' || 'NATURE' => 'stamp-hidden',
      'MOMENT' => 'stamp-moments',
      _ => 'stamp-taste',
    };
  }

  @override
  Widget build(BuildContext context) => QuestArt(
    assetFor(category, locked: locked, isCoto: isCoto),
    width: size,
    height: size,
  );
}

class SimulationLabel extends StatelessWidget {
  const SimulationLabel({super.key});

  @override
  Widget build(BuildContext context) => const Text(
    'SIMULASI',
    style: TextStyle(
      color: questMaroon,
      fontSize: 11,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.8,
    ),
  );
}

class QuestCard extends StatelessWidget {
  const QuestCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: questBorder),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Color(0xffdec9ac), offset: Offset(0, 3)),
      ],
    ),
    child: child,
  );
}

class RemoteContent<T> extends StatelessWidget {
  const RemoteContent({
    super.key,
    required this.future,
    required this.retry,
    required this.builder,
    this.loading,
    this.hideSecondaryStatus = false,
  });

  final Future<T> future;
  final VoidCallback retry;
  final Widget Function(T) builder;
  final Widget? loading;
  final bool hideSecondaryStatus;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        if (hideSecondaryStatus) return const SizedBox.shrink();
        return loading ?? const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        if (hideSecondaryStatus) return const SizedBox.shrink();
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(failureText(snapshot.error!), textAlign: TextAlign.center),
                TextButton(onPressed: retry, child: const Text('Coba lagi')),
              ],
            ),
          ),
        );
      }
      return builder(snapshot.data as T);
    },
  );
}

String failureText(Object error) => error is QuestFailure
    ? error.message
    : 'Permintaan gagal. Silakan coba lagi.';

void showFailure(BuildContext context, Object error) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(failureText(error))));
}

String rupiah(int value) {
  final parts = value.toString().split('').reversed.toList();
  final groups = <String>[];
  for (var index = 0; index < parts.length; index += 3) {
    groups.add(parts.skip(index).take(3).toList().reversed.join());
  }
  return 'Rp${groups.reversed.join('.')}';
}

String displayWita(String value) {
  final time = DateTime.parse(value).toUtc().add(const Duration(hours: 8));
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.day)}/${two(time.month)}/${time.year} '
      '${two(time.hour)}:${two(time.minute)} WITA';
}

class QuestReveal extends StatelessWidget {
  const QuestReveal({
    super.key,
    required this.child,
    this.travel = const Offset(0, 10),
  });

  final Widget child;
  final Offset travel;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 330),
      curve: Curves.easeOutCubic,
      builder: (_, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: travel * (1 - progress),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class QuestFeedback extends StatelessWidget {
  const QuestFeedback({
    super.key,
    required this.art,
    required this.title,
    required this.message,
    this.details,
  });

  final String art;
  final String title;
  final String message;
  final Widget? details;

  @override
  Widget build(BuildContext context) => QuestReveal(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        QuestArt(art, height: 184, width: 195),
        const SizedBox(height: 20),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: questMuted, fontSize: 16, height: 1.45),
        ),
        if (details != null) ...[const SizedBox(height: 14), details!],
      ],
    ),
  );
}
