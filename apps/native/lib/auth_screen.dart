import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'auth_client.dart';
import 'quest/api.dart';
import 'quest/launch_screens.dart';
import 'quest/shell.dart';

const _maroon = Color(0xff8b1e1e);
const _brown = Color(0xff4a2b1a);
const _surface = Color(0xfffbf6ed);
const _cream = Color(0xfff3e6d3);
const _blue = Color(0xffe2edf7);
const _googleClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

enum _Page { welcome, options, email, register, merchant, guest, profile }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.baseUrl,
    required this.healthPage,
  });
  final String baseUrl;
  final WidgetBuilder healthPage;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _http = http.Client();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  final _form = GlobalKey<FormState>();
  late final _auth = AuthClient(
    widget.baseUrl,
    _http,
    const FlutterSecureStorage(),
  );
  late final _quest = QuestApi(
    widget.baseUrl,
    _http,
    _auth.readToken,
    _sessionExpired,
  );
  Future<void>? _googleInitialization;

  Future<void> _sessionExpired() async {
    await _auth.forgetSession();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _user = null;
      _page = _Page.options;
      _error = 'Sesi berakhir. Silakan masuk lagi.';
    });
  }

  _Page _page = _Page.welcome;
  AuthUser? _user;
  String? _error;
  bool _restoring = true;
  bool _restoreFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _restore(showSplash: true);
  }

  @override
  void dispose() {
    _http.close();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _restore({bool showSplash = false}) async {
    final minimum = showSplash
        ? Future<void>.delayed(QuestSplash.minimumDuration)
        : Future<void>.value();
    try {
      final user = await _auth.restore();
      await minimum;
      if (!mounted) return;
      setState(() {
        _user = user;
        _page = user == null ? _Page.welcome : _Page.profile;
        _restoreFailed = false;
      });
    } on Exception {
      await minimum;
      if (mounted) setState(() => _restoreFailed = true);
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  void _navigate(_Page page) {
    _password.clear();
    setState(() {
      _page = page;
      _error = null;
    });
  }

  Future<void> _perform(Future<AuthUser?> Function() operation) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await operation();
      if (!mounted) return;
      _user = user;
      _email.clear();
      _name.clear();
      _navigate(user == null ? _Page.options : _Page.profile);
    } on GoogleSignInException catch (error) {
      if (!mounted || error.code == GoogleSignInExceptionCode.canceled) return;
      setState(() => _error = 'Login Google gagal. Silakan coba lagi.');
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _error = 'Permintaan gagal. Periksa koneksi dan coba lagi.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    if (_page == _Page.register) {
      _perform(() => _auth.register(email, password, _name.text.trim()));
    } else {
      _perform(
        () => _auth.login(email, password, merchant: _page == _Page.merchant),
      );
    }
  }

  Future<AuthUser> _signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    await (_googleInitialization ??= google.initialize(
      serverClientId: _googleClientId,
    ));
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null) {
      throw const AuthFailure('Google tidak mengirim token masuk.');
    }
    return _auth.google(token);
  }

  Widget _roles() => Container(
    height: 48,
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: _cream,
      border: Border.all(color: const Color(0xffe8dac6)),
      borderRadius: BorderRadius.circular(24),
    ),
    child: Row(
      children: [
        for (final role in const [_Page.options, _Page.merchant])
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor:
                    (_page == _Page.merchant) == (role == _Page.merchant)
                    ? _maroon
                    : Colors.transparent,
                foregroundColor:
                    (_page == _Page.merchant) == (role == _Page.merchant)
                    ? Colors.white
                    : _brown,
                minimumSize: const Size(0, 40),
                padding: EdgeInsets.zero,
              ),
              onPressed: _busy ? null : () => _navigate(role),
              child: Text(role == _Page.merchant ? 'Merchant' : 'Wisatawan'),
            ),
          ),
      ],
    ),
  );

  Widget _notice(String title, String description) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _blue,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xff236bb1),
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 4),
        Text(description),
      ],
    ),
  );

  Widget _asset(String name, double size) => SvgPicture.asset(
    'assets/auth/$name.svg',
    width: size,
    height: size,
    excludeFromSemantics: true,
  );

  Widget _options() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _roles(),
      const SizedBox(height: 16),
      Row(
        children: [
          _asset('qoqo', 92),
          const SizedBox(width: 12),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                'Mau lihat-lihat dulu juga boleh. Akun baru perlu saat menyimpan paspor atau klaim voucher.',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 24),
      Center(child: _asset('passport', 122)),
      const SizedBox(height: 24),
      OutlinedButton(
        onPressed: _busy || _googleClientId.isEmpty
            ? null
            : () => _perform(_signInWithGoogle),
        child: const Text('Lanjut dengan Google'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _busy ? null : () => _navigate(_Page.email),
        child: const Text('Masuk dengan email'),
      ),
      const SizedBox(height: 8),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xfff3b600),
          foregroundColor: _brown,
        ),
        onPressed: _busy ? null : () => _navigate(_Page.guest),
        child: const Text('Lanjut sebagai Tamu'),
      ),
      const SizedBox(height: 12),
      _notice(
        'Sebagai tamu',
        'Kamu bisa melihat katalog dan rekomendasi dasar.',
      ),
    ],
  );

  Widget _credentials() {
    final merchant = _page == _Page.merchant;
    final registering = _page == _Page.register;
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (merchant) ...[
            _roles(),
            const SizedBox(height: 16),
            Center(child: _asset('qoqo', 112)),
            const SizedBox(height: 18),
            Text(
              'Masuk sebagai Merchant',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const Text('Verifikasi voucher wisatawan langsung dari toko kamu.'),
            const SizedBox(height: 16),
          ],
          if (registering) ...[
            TextFormField(
              controller: _name,
              enabled: !_busy,
              decoration: const InputDecoration(labelText: 'Nama'),
              validator: (value) =>
                  value!.trim().isEmpty ? 'Masukkan nama.' : null,
              maxLength: 100,
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            key: const Key('auth-email'),
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: merchant ? 'Email toko' : 'Email',
            ),
            validator: (value) => value!.trim().contains('@')
                ? null
                : 'Masukkan email yang valid.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('auth-password'),
            controller: _password,
            enabled: !_busy,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Kata sandi'),
            validator: (value) => value!.length < (registering ? 8 : 1)
                ? (registering
                      ? 'Gunakan minimal 8 karakter.'
                      : 'Masukkan kata sandi.')
                : null,
          ),
          if (merchant) ...[
            const SizedBox(height: 16),
            _notice(
              'Akun merchant simulasi',
              'Akun dibuat oleh tim Makassar Quest.',
            ),
          ],
          const SizedBox(height: 20),
          if (_error != null) _errorMessage(context),
          if (!merchant) _submitButton(registering ? 'Daftar' : 'Masuk'),
          if (!merchant)
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _navigate(registering ? _Page.email : _Page.register),
              child: Text(
                registering ? 'Sudah punya akun? Masuk' : 'Daftar dengan email',
              ),
            ),
        ],
      ),
    );
  }

  Widget _submitButton(String label) => FilledButton(
    key: const Key('auth-submit'),
    onPressed: _busy ? null : _submit,
    child: Text(label),
  );

  Widget _errorMessage(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        _error!,
        key: const Key('auth-error'),
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_restoring) return const QuestSplash();
    if (!_restoreFailed && _page == _Page.welcome) {
      return QuestWelcome(
        onExplore: () => _navigate(_Page.guest),
        onSignIn: () => _navigate(_Page.options),
      );
    }
    if (!_restoring &&
        !_restoreFailed &&
        (_page == _Page.profile || _page == _Page.guest)) {
      return QuestShell(
        api: _quest,
        user: _user,
        signIn: () => _navigate(_Page.options),
        logout: () => _perform(() async {
          await _auth.logout();
          return null;
        }),
        healthPage: widget.healthPage,
        authError: _error,
        signingOut: _busy,
      );
    }
    final title = switch (_page) {
      _Page.options => 'Masuk atau daftar',
      _Page.email => 'Masuk dengan email',
      _Page.register => 'Daftar dengan email',
      _Page.merchant => 'Merchant',
      _Page.guest => 'Mode tamu',
      _Page.profile => 'Akun',
      _Page.welcome => 'Makassar Quest',
    };
    final back = switch (_page) {
      _Page.options => _Page.welcome,
      _Page.email || _Page.register || _Page.guest => _Page.options,
      _ => null,
    };
    return Scaffold(
      backgroundColor: _surface,
      bottomNavigationBar: _page == _Page.merchant
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: SizedBox(
                    width: double.infinity,
                    child: _submitButton('Masuk'),
                  ),
                ),
              ),
            )
          : null,
      appBar: _page == _Page.merchant
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              backgroundColor: _surface,
              title: Text(title),
              leading: back != null && !_restoring && !_restoreFailed
                  ? IconButton(
                      tooltip: 'Kembali',
                      onPressed: _busy ? null : () => _navigate(back),
                      icon: _asset('back', 24),
                    )
                  : null,
            ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (_restoring)
                  const LinearProgressIndicator()
                else if (_restoreFailed) ...[
                  const Text(
                    'Sesi belum dapat diperiksa. Periksa koneksi dan coba lagi.',
                  ),
                  OutlinedButton(
                    onPressed: () {
                      setState(() => _restoring = true);
                      _restore();
                    },
                    child: const Text('Coba lagi'),
                  ),
                ] else ...[
                  if (_busy) const LinearProgressIndicator(),
                  if (_error != null &&
                      !{
                        _Page.email,
                        _Page.register,
                        _Page.merchant,
                      }.contains(_page))
                    _errorMessage(context),
                  switch (_page) {
                    _Page.options => _options(),
                    _Page.email ||
                    _Page.register ||
                    _Page.merchant => _credentials(),
                    _Page.profile || _Page.guest => const SizedBox.shrink(),
                    _Page.welcome => FilledButton(
                      onPressed: () => _navigate(_Page.options),
                      child: const Text('Masuk atau daftar'),
                    ),
                  },
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
