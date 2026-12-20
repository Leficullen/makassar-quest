import 'package:flutter/material.dart';

import '../auth_client.dart';
import 'api.dart';
import 'catalog.dart';
import 'components.dart';
import 'discovery.dart';
import 'experience_detail.dart';
import 'merchant.dart';
import 'passport.dart';
import 'profile.dart';
import 'vouchers.dart';

class QuestShell extends StatefulWidget {
  const QuestShell({
    super.key,
    required this.api,
    required this.user,
    required this.signIn,
    required this.logout,
    required this.healthPage,
    this.authError,
    this.onboarding,
    this.signingOut = false,
  });

  final QuestApi api;
  final AuthUser? user;
  final VoidCallback signIn;
  final VoidCallback logout;
  final WidgetBuilder healthPage;
  final String? authError;
  final bool signingOut;
  final PreferenceResult? onboarding;

  @override
  State<QuestShell> createState() => _QuestShellState();
}

class _QuestShellState extends State<QuestShell> {
  int _tab = 0;
  int _discoveryVersion = 0;
  int _catalogVersion = 0;
  String? _category;
  late Json _guestPreferences = _tourist
      ? emptyPreferences
      : widget.onboarding?.preferences ?? emptyPreferences;
  late Json? _discoveryLocation = widget.onboarding?.location;
  bool get _tourist => widget.user != null && !widget.user!.isMerchant;

  void _requireLogin() {
    Navigator.of(context).popUntil((route) => route.isFirst);
    widget.signIn();
  }

  void _explore([String? category]) => setState(() {
    _category = category;
    _catalogVersion++;
    _tab = 1;
  });

  void _open(Experience item, [String? reason]) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => ExperienceDetail(
          api: widget.api,
          initial: item,
          tourist: _tourist,
          capture: _capture,
          requireLogin: _requireLogin,
          next: _next,
          reason: reason,
        ),
      ),
    );
  }

  Future<void> _preferences() async {
    final result = await Navigator.push<PreferenceResult>(
      context,
      MaterialPageRoute(
        builder: (_) => PreferencesScreen(
          api: widget.api,
          guest: _tourist ? null : _guestPreferences,
        ),
      ),
    );
    if (result != null && mounted) {
      setState(() {
        if (!_tourist) _guestPreferences = result.preferences;
        _discoveryLocation = result.location;
        _discoveryVersion++;
      });
    }
  }

  void _next() {
    if (!_tourist) return _requireLogin();
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Penemuan berikutnya')),
          body: DiscoveryScreen(
            api: widget.api,
            next: true,
            initialLocation: _discoveryLocation,
            onOpen: _open,
            onExplore: (category) {
              Navigator.of(context).popUntil((route) => route.isFirst);
              _explore(category);
            },
            onPreferences: _preferences,
          ),
        ),
      ),
    );
  }

  Future<void> _capture([Experience? item]) async {
    if (!_tourist) return _requireLogin();
    final result = await Navigator.push<Json>(
      context,
      MaterialPageRoute(
        builder: (_) => CaptureScreen(api: widget.api, experience: item),
      ),
    );
    if (result == null || !mounted) return;
    final isNew = result['isNewStamp'] == true;
    final stamp = result['stamp'] as Json;
    final choice = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          backgroundColor: isNew ? questCream : questSurface,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              children: [
                Text(
                  isNew ? 'New Discovery!' : 'Stamp ini sudah kamu punya',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    color: questMaroon,
                    fontSize: 28,
                  ),
                ),
                const SizedBox(height: 20),
                Center(
                  child: QuestArt(
                    isNew ? 'stamp-celebration' : 'duplicate-stamp',
                    height: 190,
                    width: 210,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    QuestStampArt(
                      category: item?.category,
                      isCoto: item?.isCoto ?? false,
                      size: 56,
                    ),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        stamp['name'] as String,
                        style: Theme.of(
                          context,
                        ).textTheme.titleLarge?.copyWith(color: questBrown),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  isNew
                      ? 'Pengalaman ini berhasil ditambahkan ke paspor-mu.'
                      : 'Foto baru berhasil ditambahkan sebagai kenangan di paspor-mu.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: questMuted,
                    fontSize: 14.5,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 18),
                QuestCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    children: [
                      Text(
                        isNew
                            ? 'Progres paspor bertambah!'
                            : 'Kenangan baru tersimpan',
                        style: const TextStyle(
                          color: questBrown,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: const LinearProgressIndicator(
                          value: 1,
                          minHeight: 8,
                          backgroundColor: questCream,
                          color: questGold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () => Navigator.pop(context, 'passport'),
                  child: const Text('Lihat Passport'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.pop(context, 'next'),
                  child: const Text('Lanjut Jelajahi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'passport':
        Navigator.of(context).popUntil((route) => route.isFirst);
        setState(() => _tab = 2);
      case 'next':
        _next();
    }
  }

  void _showProfile() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (profileContext) => ProfileScreen(
          api: widget.api,
          user: widget.user,
          readGuestPreferences: () => _guestPreferences,
          editPreferences: _preferences,
          onPassport: () {
            Navigator.pop(profileContext);
            setState(() => _tab = 2);
          },
          onExit: widget.signingOut
              ? null
              : () {
                  Navigator.pop(profileContext);
                  if (_tourist) {
                    widget.logout();
                  } else {
                    _requireLogin();
                  }
                },
          healthPage: widget.healthPage,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    if (user?.isMerchant == true) {
      return MerchantScreen(
        api: widget.api,
        displayName: user!.displayName,
        logout: widget.logout,
        authError: widget.authError,
        signingOut: widget.signingOut,
      );
    }
    final pages = [
      DiscoveryScreen(
        key: ValueKey(_discoveryVersion),
        api: widget.api,
        onOpen: _open,
        onExplore: _explore,
        onPreferences: _preferences,
        initialLocation: _discoveryLocation,
        guestPreferences: _tourist ? null : _guestPreferences,
      ),
      CatalogScreen(
        key: ValueKey(_catalogVersion),
        api: widget.api,
        open: _open,
        initialCategory: _category,
      ),
      if (_tourist)
        PassportScreen(
          api: widget.api,
          displayName: user!.displayName,
          explore: _next,
        )
      else
        Center(
          child: FilledButton(
            onPressed: _requireLogin,
            child: const Text('Masuk untuk membuka paspor'),
          ),
        ),
      RewardsScreen(
        api: widget.api,
        tourist: _tourist,
        requireLogin: _requireLogin,
        continueExploring: () => setState(() => _tab = 0),
      ),
    ];
    final displayName = user?.displayName ?? 'Penjelajah';
    final initials = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();
    return Scaffold(
      appBar: _tab == 1
          ? null
          : _tab == 0
          ? AppBar(
              toolbarHeight: 68,
              titleSpacing: 16,
              title: Row(
                children: [
                  Tooltip(
                    message: 'Profil',
                    child: InkWell(
                      onTap: _showProfile,
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: questMaroon,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials.isEmpty ? 'P' : initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontFamily: 'Poppins',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Halo, $displayName!',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 16.5,
                            fontWeight: FontWeight.w700,
                            color: questBrown,
                          ),
                        ),
                        const Text(
                          'Makassar · Sulawesi Selatan',
                          style: TextStyle(
                            fontFamily: 'Inter',
                            fontSize: 12,
                            fontWeight: FontWeight.w400,
                            color: questMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Material(
                    color: Colors.white,
                    shape: const CircleBorder(
                      side: BorderSide(color: questBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: IconButton(
                      onPressed: _preferences,
                      tooltip: 'Preferensi',
                      icon: const Icon(
                        Icons.tune_rounded,
                        size: 20,
                        color: questBrown,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : AppBar(
              title: Text(
                ['Home', 'Explore', 'Paspor', 'Reward lokal'][_tab],
              ),
              actions: [
                IconButton(
                  onPressed: _showProfile,
                  tooltip: 'Profil',
                  icon: const Icon(Icons.account_circle_outlined),
                ),
              ],
            ),
      body: Column(
        children: [
          if (widget.authError != null)
            Text(widget.authError!, style: const TextStyle(color: questMaroon)),
          Expanded(
            child: QuestReveal(key: ValueKey(_tab), child: pages[_tab]),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        height: 72,
        indicatorColor: const Color(0xfffbe5ab),
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 240),
        selectedIndex: _tab >= 2 ? _tab + 1 : _tab,
        onDestinationSelected: (index) {
          if (index == 2) {
            _capture();
          } else {
            setState(() => _tab = index > 2 ? index - 1 : index);
          }
        },
        destinations: [
          const NavigationDestination(
            icon: QuestArt('home', width: 20, height: 20),
            label: 'Home',
          ),
          const NavigationDestination(
            icon: QuestArt('explore', width: 20, height: 20),
            label: 'Explore',
          ),
          NavigationDestination(
            icon: DecoratedBox(
              decoration: BoxDecoration(
                color: questMaroon,
                shape: BoxShape.circle,
                border: Border.all(color: questGold, width: 3),
              ),
              child: const SizedBox.square(
                dimension: 44,
                child: Center(
                  child: QuestArt('capture', width: 22, height: 22),
                ),
              ),
            ),
            label: 'Capture',
          ),
          const NavigationDestination(
            icon: QuestArt('passport', width: 20, height: 20),
            label: 'Paspor',
          ),
          const NavigationDestination(
            icon: QuestArt('rewards', width: 20, height: 20),
            label: 'Rewards',
          ),
        ],
      ),
    );
  }
}
