import 'package:flutter/material.dart';

import '../auth_client.dart';
import 'api.dart';
import 'catalog.dart';
import 'components.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.api,
    required this.user,
    required this.readGuestPreferences,
    required this.editPreferences,
    required this.onPassport,
    required this.onExit,
    required this.healthPage,
  });

  final QuestApi api;
  final AuthUser? user;
  final Json Function() readGuestPreferences;
  final Future<void> Function() editPreferences;
  final VoidCallback onPassport;
  final VoidCallback? onExit;
  final WidgetBuilder healthPage;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late Future<Json> _preferences = _loadPreferences();
  late final Future<Json>? _passport = widget.user == null
      ? null
      : widget.api.get('passport');

  Future<Json> _loadPreferences() async {
    if (widget.user == null) return widget.readGuestPreferences();
    return widget.api.get('preferences');
  }

  Future<void> _editPreferences() async {
    await widget.editPreferences();
    if (mounted) setState(() => _preferences = _loadPreferences());
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final name = user?.displayName ?? 'Penjelajah';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .where((part) => part.isNotEmpty)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: questMaroon,
                foregroundColor: Colors.white,
                child: Text(initials, style: const TextStyle(fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.titleLarge),
                    Text(user == null ? 'Mode tamu' : 'Akun wisatawan'),
                    if (user?.isDemo == true) const SimulationLabel(),
                  ],
                ),
              ),
            ],
          ),
          FutureBuilder<Json>(
            future: _preferences,
            builder: (context, snapshot) {
              final preferences = snapshot.data;
              final interests =
                  (preferences?['interests'] as List?)?.whereType<String>() ??
                  const <String>[];
              if (interests.isEmpty) return const SizedBox.shrink();
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final interest in interests)
                      _ProfileInterest(
                        label: categoryLabels[interest] ?? interest,
                      ),
                  ],
                ),
              );
            },
          ),
          if (user != null) ...[
            const SizedBox(height: 16),
            _ProfileCard(
              child: FutureBuilder<Json>(
                future: _passport,
                builder: (context, snapshot) {
                  final passport = snapshot.data;
                  return ListTile(
                    leading: const QuestArt(
                      'profile-passport',
                      width: 48,
                      height: 48,
                    ),
                    title: Text(
                      passport == null
                          ? 'Paspor Penjelajah'
                          : "${passport['collectedCount']} dari ${passport['totalCollectibles']} stamp",
                    ),
                    subtitle: passport == null
                        ? null
                        : const Text('Paspor Penjelajah'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: widget.onPassport,
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 16),
          _ProfileCard(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.tune, color: questMaroon),
                  title: const Text('Preferensi perjalanan'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _editPreferences,
                ),
                const ListTile(
                  leading: QuestArt('profile-info', width: 22, height: 22),
                  title: Text('Bahasa'),
                  trailing: Text('Indonesia'),
                ),
                ListTile(
                  leading: const QuestArt(
                    'profile-location',
                    width: 22,
                    height: 22,
                  ),
                  title: const Text('Lokasi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _editPreferences,
                ),
                ListTile(
                  leading: const QuestArt(
                    'profile-lock',
                    width: 22,
                    height: 22,
                  ),
                  title: const Text('Privasi & data'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Privasi & data'),
                      content: Text(
                        [
                          if (user != null) user.email,
                          'Lokasi dipakai saat kamu mengaktifkannya untuk rekomendasi.',
                          'Foto yang disimpan sebagai kenangan hanya tersedia melalui akunmu.',
                        ].join('\n\n'),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Tutup'),
                        ),
                      ],
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(
                    Icons.monitor_heart_outlined,
                    color: questMaroon,
                  ),
                  title: const Text('Periksa koneksi'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: widget.healthPage),
                  ),
                ),
                ListTile(
                  leading: const QuestArt(
                    'profile-exit',
                    width: 22,
                    height: 22,
                  ),
                  title: Text(user == null ? 'Masuk atau daftar' : 'Keluar'),
                  trailing: const Icon(Icons.chevron_right),
                  enabled: widget.onExit != null,
                  onTap: widget.onExit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => QuestCard(
    padding: EdgeInsets.zero,
    child: Material(
      type: MaterialType.transparency,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}

class _ProfileInterest extends StatelessWidget {
  const _ProfileInterest({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: const ShapeDecoration(
      color: questMaroon,
      shape: StadiumBorder(),
    ),
    child: Text(
      '✓  $label',
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
    ),
  );
}
