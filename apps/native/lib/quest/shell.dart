import 'package:flutter/material.dart';

import '../auth_client.dart';
import 'api.dart';
import 'catalog.dart';
import 'components.dart';
import 'discovery.dart';
import 'experience_detail.dart';
import 'merchant.dart';
import 'passport.dart';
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
    this.signingOut = false,
  });

  final QuestApi api;
  final AuthUser? user;
  final VoidCallback signIn;
  final VoidCallback logout;
  final WidgetBuilder healthPage;
  final String? authError;
  final bool signingOut;

  @override
  State<QuestShell> createState() => _QuestShellState();
}

class _QuestShellState extends State<QuestShell> {
  int _tab = 0;
  int _discoveryVersion = 0;
  int _catalogVersion = 0;
  String? _category;
  Json _guestPreferences = emptyPreferences;
  Json? _discoveryLocation;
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
          appBar: AppBar(backgroundColor: isNew ? questCream : questSurface),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
            children: [
              QuestFeedback(
                art: isNew ? 'stamp-celebration' : 'duplicate-stamp',
                title: isNew ? 'New Discovery!' : 'Stamp ini sudah kamu punya',
                message: isNew
                    ? 'Pengalaman ini berhasil ditambahkan ke paspor-mu.'
                    : 'Foto baru berhasil ditambahkan sebagai kenangan.',
                details: QuestCard(
                  child: Row(
                    children: [
                      const QuestArt('stamp-taste', width: 54, height: 54),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          stamp['name'] as String,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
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
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.user?.displayName ?? 'Mode tamu',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (widget.user?.isDemo == true) const SimulationLabel(),
              if (_tourist) ...[
                const Text('Akun wisatawan'),
                Text(widget.user!.email),
              ],
              TextButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  _preferences();
                },
                child: const Text('Preferensi perjalanan'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: widget.healthPage),
                  );
                },
                child: const Text('Periksa koneksi'),
              ),
              FilledButton(
                onPressed: widget.signingOut
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        if (_tourist) {
                          widget.logout();
                        } else {
                          _requireLogin();
                        }
                      },
                child: Text(_tourist ? 'Keluar' : 'Masuk atau daftar'),
              ),
            ],
          ),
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
    return Scaffold(
      appBar: AppBar(
        title: Text(
          [
            'Halo, ${user?.displayName ?? 'Penjelajah'}!',
            'Explore',
            'Paspor',
            'Reward lokal',
          ][_tab],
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
