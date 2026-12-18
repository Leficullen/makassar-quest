import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'components.dart';

class QuestSplash extends StatelessWidget {
  const QuestSplash({super.key});

  static const minimumDuration = Duration(milliseconds: 1100);

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      body: Semantics(
        label: 'Memuat Makassar Quest',
        liveRegion: true,
        child: SizedBox.expand(
          child: FittedBox(
            fit: BoxFit.fill,
            child: SizedBox(
              width: 390,
              height: 844,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const _Artwork('splash-sky'),
                  const _Layer('sun-halo', 390, 844, 35.55, 6.41, 24.17, 6.41),
                  const _Layer(
                    'sun-shadow',
                    390,
                    844,
                    45.02,
                    22.31,
                    30.09,
                    23.85,
                  ),
                  const _Layer('sun', 390, 844, 44.43, 23.08, 30.69, 23.08),
                  const _Layer('wave-light', 390, 844, 63.27, -7.69, 0, 0),
                  const _Layer('wave-mid', 390, 844, 75.12, -7.69, 0, 0),
                  const _Layer('wave-dark', 390, 844, 88.15, -7.69, 0, 0),
                  const _Layer('pinisi', 390, 844, 57.40, 15.73, 18.36, 20.38),
                  const _Layer(
                    'splash-palm',
                    390,
                    844,
                    74.06,
                    63.95,
                    -1.43,
                    -20.92,
                  ),
                  Positioned(
                    left: 111,
                    top: 84,
                    width: 168,
                    height: 168,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: reducedMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 650),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, child) => Opacity(
                        opacity: value,
                        child: Transform.scale(
                          scale: 0.9 + 0.1 * value,
                          child: child,
                        ),
                      ),
                      child: const _QuestLogo(),
                    ),
                  ),
                  const Positioned(
                    top: 264,
                    left: 16,
                    right: 16,
                    child: Column(
                      children: [
                        Text(
                          'Makassar Quest',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: questBrown,
                            fontSize: 32,
                            height: 1.25,
                            fontFamily: 'Poppins',
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Jelajahi Makassar, Kumpulkan Cerita,\nDukung Lokal.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: questBrown,
                            fontSize: 14,
                            height: 1.43,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 800,
                    left: 170,
                    child: Row(
                      children: [
                        for (var index = 0; index < 3; index++)
                          Padding(
                            padding: EdgeInsets.only(right: index < 2 ? 10 : 0),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: 0.25, end: 1),
                              duration: reducedMotion
                                  ? Duration.zero
                                  : Duration(milliseconds: 280 + 150 * index),
                              curve: Curves.easeOutCubic,
                              builder: (_, value, child) =>
                                  Opacity(opacity: value, child: child),
                              child: const SizedBox.square(
                                dimension: 10,
                                child: _Artwork('loading-dot'),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class QuestWelcome extends StatelessWidget {
  const QuestWelcome({
    super.key,
    required this.onExplore,
    required this.onSignIn,
  });

  final VoidCallback onExplore;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AspectRatio(
                    aspectRatio: 390 / 380,
                    child: _WelcomeArtwork(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Makassar menunggu untuk kamu jelajahi.',
                          style: Theme.of(context).textTheme.headlineLarge,
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'Temukan kuliner, budaya, dan produk lokal sesuai waktumu, lalu simpan ceritanya di paspor digital.',
                          style: TextStyle(
                            color: questMuted,
                            fontSize: 16,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          onPressed: onExplore,
                          child: const Text('Mulai Jelajahi'),
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: onSignIn,
                          child: const Text('Sudah punya akun? Masuk'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _WelcomeArtwork extends StatelessWidget {
  const _WelcomeArtwork();

  @override
  Widget build(BuildContext context) => const FittedBox(
    fit: BoxFit.contain,
    child: SizedBox(
      width: 390,
      height: 380,
      child: Stack(
        children: [
          Positioned(
            left: -113,
            top: 0,
            width: 617.5,
            height: 380,
            child: Stack(
              fit: StackFit.expand,
              children: [
                _Artwork('city-sky'),
                _Layer(
                  'city-sun-shadow',
                  617.5,
                  380,
                  9.79,
                  10.13,
                  70.21,
                  77.56,
                ),
                _Layer('city-sun', 617.5, 380, 8.75, 10.51, 71.25, 77.18),
                _Layer('cloud-left', 617.5, 380, 11.29, 76.16, 80.83, 10.21),
                _Layer('cloud-center', 617.5, 380, 7.5, 44.51, 87.08, 46.12),
                _Layer('city-land', 617.5, 380, 57.59, 0, 25, 0),
                Positioned(
                  left: 31.67,
                  top: 120.33,
                  width: 213.75,
                  height: 213.75,
                  child: _Artwork('mosque'),
                ),
                Positioned(
                  left: 213.75,
                  top: 102.92,
                  width: 245.417,
                  height: 245.417,
                  child: _Artwork('fort'),
                ),
                Positioned(
                  left: 427.5,
                  top: 120.33,
                  width: 213.75,
                  height: 213.75,
                  child: _Artwork('house'),
                ),
                _Layer('road-base', 617.5, 380, 77.5, 0, 0, 0),
                _Layer('road', 617.5, 380, 82.5, 0, 5.83, 0),
                Positioned(
                  left: 13.4,
                  right: 13.4,
                  top: 333.3,
                  height: 4.76,
                  child: _Artwork('lane-markings'),
                ),
                _Layer('city-palm-left', 617.5, 380, 54.29, 88, 19.45, -3.54),
                _Layer(
                  'city-palm-right',
                  617.5,
                  380,
                  54.29,
                  -4.56,
                  19.45,
                  89.03,
                ),
                Positioned(
                  left: 95,
                  top: 261.25,
                  width: 102.917,
                  height: 102.917,
                  child: _Artwork('becak'),
                ),
                Positioned(
                  left: 380,
                  top: 258.08,
                  width: 107.667,
                  height: 107.667,
                  child: _Artwork('pete-pete'),
                ),
              ],
            ),
          ),
          Positioned(
            left: 16,
            top: 14.5,
            width: 50,
            height: 50,
            child: _QuestLogo(),
          ),
          Positioned(
            left: 73.5,
            top: 21,
            child: Text.rich(
              TextSpan(
                text: 'Makassar\n',
                children: [
                  TextSpan(
                    text: 'Quest',
                    style: TextStyle(color: questMaroon),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: 18,
                fontFamily: 'Poppins',
                fontWeight: FontWeight.w700,
                color: questBrown,
                height: 1.1,
              ),
            ),
          ),
          Positioned(
            left: 176,
            top: 176,
            width: 210,
            height: 210,
            child: _Artwork('welcome-qoqo'),
          ),
        ],
      ),
    ),
  );
}

class _QuestLogo extends StatelessWidget {
  const _QuestLogo();

  @override
  Widget build(BuildContext context) => const FittedBox(
    child: SizedBox.square(
      dimension: 100,
      child: Stack(
        children: [
          _Layer('handle-shadow', 100, 100, 63.2, 13.4, 4.2, 61.8),
          _Layer('handle', 100, 100, 63, 15, 6, 61.8),
          _Layer('handle-trim', 100, 100, 69.5, 21.5, 11.9, 66.3),
          _Layer('handle-glint', 100, 100, 69.7, 22.9, 20.3, 64.9),
          _Layer('rim-shadow', 100, 100, 11.2, 16.8, 18.4, 12.8),
          _Layer('rim', 100, 100, 9.8, 17.8, 19.8, 11.8),
          _Layer('lens', 100, 100, 16.6, 24.6, 26.6, 18.6),
          _Layer('lens-glint', 100, 100, 15.9, 58.7, 60.7, 17.9),
          Positioned(
            left: 18.6,
            top: 16.6,
            width: 56.8,
            height: 56.8,
            child: ClipOval(
              child: Stack(
                children: [
                  Positioned(
                    left: -2.6,
                    top: -2.6,
                    width: 62.4,
                    height: 66,
                    child: _Artwork('lens-scene'),
                  ),
                ],
              ),
            ),
          ),
          _Layer('glass-streak', 100, 100, 21.6, 60.4, 60.4, 22.8),
          _Layer('glass-dot', 100, 100, 42.8, 74.4, 54, 22.4),
        ],
      ),
    ),
  );
}

class _Layer extends StatelessWidget {
  const _Layer(
    this.name,
    this.width,
    this.height,
    this.top,
    this.right,
    this.bottom,
    this.left,
  );

  final String name;
  final double width, height, top, right, bottom, left;

  @override
  Widget build(BuildContext context) => Positioned(
    left: width * left / 100,
    top: height * top / 100,
    width: width * (100 - left - right) / 100,
    height: height * (100 - top - bottom) / 100,
    child: _Artwork(name),
  );
}

class _Artwork extends StatelessWidget {
  const _Artwork(this.name);
  final String name;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/launch/$name.svg',
    fit: BoxFit.fill,
    excludeFromSemantics: true,
  );
}
