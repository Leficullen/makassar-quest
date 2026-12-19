import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'auth_client.dart';
import 'google_button_stub.dart'
    if (dart.library.js_interop) 'google_button_web.dart'
    as google_button;
import 'quest/api.dart';
import 'quest/components.dart';
import 'quest/discovery.dart';
import 'quest/launch_screens.dart';
import 'quest/shell.dart';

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
  final _merchantForm = GlobalKey<FormState>();
  final _rolePages = PageController(keepPage: false);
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
  static Future<void>? _googleInitialization;
  StreamSubscription<GoogleSignInAuthenticationEvent>? _googleEvents;
  bool _googleReady = false;

  Future<void> _sessionExpired() async {
    await _auth.forgetSession();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _user = null;
      _onboarding = null;
      _page = _Page.options;
      _error = 'Sesi berakhir. Silakan masuk lagi.';
    });
  }

  _Page _page = _Page.welcome;
  AuthUser? _user;
  PreferenceResult? _onboarding;
  String? _error;
  bool _restoring = true;
  bool _restoreFailed = false;
  bool _busy = false;
  bool _showPassword = false;

  @override
  void initState() {
    super.initState();
    _restore(showSplash: true);
    if (kIsWeb && _googleClientId.isNotEmpty) {
      _initializeWebGoogle();
    }
  }

  @override
  void dispose() {
    _googleEvents?.cancel();
    _http.close();
    _email.dispose();
    _password.dispose();
    _name.dispose();
    _rolePages.dispose();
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
    FocusScope.of(context).unfocus();
    _password.clear();
    setState(() {
      _page = page;
      _error = null;
      _showPassword = false;
    });
  }

  Future<PreferenceResult?> _openOnboarding({Json? guest}) =>
      Navigator.of(context).push<PreferenceResult>(
        MaterialPageRoute(
          builder: (_) =>
              PreferencesScreen(api: _quest, guest: guest, onboarding: true),
        ),
      );

  Future<void> _startGuest() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final result = await _openOnboarding(
        guest: _onboarding?.preferences ?? emptyPreferences,
      );
      if (!mounted || result == null) return;
      _onboarding = result;
      _navigate(_Page.guest);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _perform(Future<AuthUser?> Function() operation) async {
    if (_busy) return;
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
      _password.clear();
      _onboarding = null;
      if (user != null && !user.isMerchant) {
        final result = await _openOnboarding();
        if (!mounted || _user != user) return;
        _onboarding = result;
      }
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
    final form = _page == _Page.merchant ? _merchantForm : _form;
    if (_busy || form.currentState?.validate() != true) return;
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

  Future<void> _initializeWebGoogle() async {
    try {
      final google = GoogleSignIn.instance;
      await (_googleInitialization ??= google.initialize(
        clientId: _googleClientId,
      ));
      if (!mounted) return;
      _googleEvents = google.authenticationEvents.listen(
        (event) {
          if (event is GoogleSignInAuthenticationEventSignIn &&
              _page == _Page.options &&
              !_busy) {
            _perform(() => _exchangeGoogleToken(event.user));
          }
        },
        onError: (Object error) {
          if (!mounted || _page != _Page.options) return;
          if (error is GoogleSignInException &&
              error.code == GoogleSignInExceptionCode.canceled) {
            return;
          }
          setState(() => _error = 'Login Google gagal. Silakan coba lagi.');
        },
      );
      setState(() => _googleReady = true);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Login Google belum tersedia. Muat ulang halaman.',
        );
      }
    }
  }

  Future<AuthUser> _exchangeGoogleToken(GoogleSignInAccount account) async {
    final token = account.authentication.idToken;
    if (token == null) {
      throw const AuthFailure('Google tidak mengirim token masuk.');
    }
    return _auth.google(token);
  }

  Future<AuthUser> _signInWithGoogle() async {
    final google = GoogleSignIn.instance;
    await (_googleInitialization ??= google.initialize(
      serverClientId: _googleClientId,
    ));
    final account = await google.authenticate();
    return _exchangeGoogleToken(account);
  }

  void _selectRole(_Page role) {
    if (role == _page) return;
    HapticFeedback.selectionClick();
    _navigate(role);
    final index = role == _Page.merchant ? 1 : 0;
    if (MediaQuery.disableAnimationsOf(context)) {
      _rolePages.jumpToPage(index);
    } else {
      _rolePages.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeInOutCubic,
      );
    }
  }

  Widget _roles() {
    final merchant = _page == _Page.merchant;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 260);
    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: questCream,
        border: Border.all(color: questBorder),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            duration: duration,
            curve: Curves.easeInOutCubic,
            alignment: merchant ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: questMaroon,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final role in const [_Page.options, _Page.merchant])
                Expanded(
                  child: Semantics(
                    selected: role == _page,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        foregroundColor: role == _page
                            ? Colors.white
                            : questMuted,
                        textStyle: const TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: _busy ? null : () => _selectRole(role),
                      child: Text(
                        role == _Page.merchant ? 'Merchant' : 'Wisatawan',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _notice(
    String title,
    String description, {
    String? secondTitle,
    String? secondDescription,
  }) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: questBlue,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _noticeHeading(title),
        const SizedBox(height: 3),
        Text(description, style: _caption),
        if (secondTitle != null && secondDescription != null) ...[
          const SizedBox(height: 4),
          _noticeHeading(secondTitle),
          const SizedBox(height: 3),
          Text(secondDescription, style: _caption),
        ],
      ],
    ),
  );

  static const _caption = TextStyle(fontSize: 12, height: 4 / 3);
  static const _body = TextStyle(fontSize: 14, height: 10 / 7);

  Widget _noticeHeading(String title) => Text(
    title,
    style: const TextStyle(
      color: Color(0xff236bb1),
      fontWeight: FontWeight.w600,
      fontSize: 14,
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
      Row(
        children: [
          _asset('qoqo', 92),
          const SizedBox(width: 12),
          const Expanded(
            child: QuestCard(
              padding: EdgeInsets.all(12),
              child: Text(
                'Mau lihat-lihat dulu juga boleh. Akun baru perlu saat menyimpan paspor atau klaim voucher.',
                style: _body,
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      Center(
        child: QuestReveal(
          travel: const Offset(0, 14),
          child: _asset('passport', 132),
        ),
      ),
      const SizedBox(height: 24),
      if (_error != null) _errorMessage(context),
      if (kIsWeb && _googleClientId.isNotEmpty && _googleReady)
        IgnorePointer(
          ignoring: _busy,
          child: Opacity(
            opacity: _busy ? 0.5 : 1,
            child: google_button.buildGoogleButton(),
          ),
        )
      else
        OutlinedButton(
          style: _outlinedStyle,
          onPressed: kIsWeb || _busy || _googleClientId.isEmpty
              ? null
              : () => _perform(_signInWithGoogle),
          child: const Text('Lanjut dengan Google'),
        ),
      const SizedBox(height: 12),
      OutlinedButton(
        style: _outlinedStyle,
        onPressed: _busy ? null : () => _navigate(_Page.email),
        child: const Text('Masuk dengan email'),
      ),
      const SizedBox(height: 12),
      FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: questGold,
          foregroundColor: questBrown,
          textStyle: _buttonText,
        ),
        onPressed: _busy ? null : _startGuest,
        child: const Text('Lanjut sebagai Tamu'),
      ),
      const SizedBox(height: 12),
      _notice(
        'Sebagai tamu',
        'Kamu bisa melihat katalog dan rekomendasi dasar.',
        secondTitle: 'Dengan akun',
        secondDescription:
            'Paspor tersimpan permanen dan voucher bisa diklaim.',
      ),
    ],
  );

  static const _buttonText = TextStyle(
    fontFamily: 'Poppins',
    fontSize: 16,
    fontWeight: FontWeight.w600,
  );
  static final _outlinedStyle = OutlinedButton.styleFrom(
    backgroundColor: Colors.white,
    minimumSize: const Size(0, 48),
    textStyle: _buttonText,
  );

  InputDecoration _merchantInput(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: questMuted, fontSize: 14),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: questBorder),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: questBorder),
    ),
  );

  Widget _merchantLabel(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(label, style: _caption.copyWith(fontWeight: FontWeight.w600)),
  );

  Widget _credentials({bool merchant = false}) {
    final registering = _page == _Page.register;
    return Form(
      key: merchant ? _merchantForm : _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (merchant) ...[
            Center(child: _asset('qoqo', 116)),
            const SizedBox(height: 20),
            Text(
              'Masuk sebagai Merchant',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            const Text(
              'Verifikasi voucher wisatawan langsung dari toko kamu.',
              style: TextStyle(color: questMuted, fontSize: 16, height: 1.25),
            ),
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
          if (merchant) _merchantLabel('Email toko'),
          TextFormField(
            key: const Key('auth-email'),
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: merchant
                ? _merchantInput('contoh: kedai@merchant.mq')
                : const InputDecoration(labelText: 'Email'),
            validator: (value) => value!.trim().contains('@')
                ? null
                : 'Masukkan email yang valid.',
          ),
          const SizedBox(height: 16),
          if (merchant) _merchantLabel('Kata sandi'),
          TextFormField(
            key: const Key('auth-password'),
            controller: _password,
            enabled: !_busy,
            obscureText: !_showPassword,
            enableSuggestions: false,
            autocorrect: false,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration:
                (merchant
                        ? _merchantInput('••••••••')
                        : const InputDecoration(labelText: 'Kata sandi'))
                    .copyWith(
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Sembunyikan kata sandi'
                            : 'Tampilkan kata sandi',
                        onPressed: _busy
                            ? null
                            : () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 20,
                          color: questMuted,
                        ),
                      ),
                    ),
            validator: (value) => value!.length < (registering ? 8 : 1)
                ? (registering
                      ? 'Gunakan minimal 8 karakter.'
                      : 'Masukkan kata sandi.')
                : null,
          ),
          if (merchant) ...[
            const SizedBox(height: 16),
            _notice(
              'Akun dibuat oleh tim Makassar Quest',
              'Toko didaftarkan dan diverifikasi dulu. Belum punya akun? Hubungi tim melalui menu bantuan.',
            ),
          ],
          if (!merchant || _error != null) const SizedBox(height: 20),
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
    style: FilledButton.styleFrom(textStyle: _buttonText),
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
        onExplore: () => _navigate(_Page.options),
        onSignIn: () => _navigate(_Page.options),
      );
    }
    if (!_restoring &&
        !_restoreFailed &&
        (_page == _Page.profile || _page == _Page.guest)) {
      return QuestShell(
        api: _quest,
        user: _user,
        onboarding: _onboarding,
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
    final rolePicker = _page == _Page.options || _page == _Page.merchant;
    final merchant = _page == _Page.merchant;
    final title = switch (_page) {
      _Page.email => 'Masuk dengan email',
      _Page.register => 'Daftar dengan email',
      _Page.welcome => 'Makassar Quest',
      _ => 'Masuk atau daftar',
    };
    final back = switch (_page) {
      _Page.options || _Page.merchant => _Page.welcome,
      _Page.email || _Page.register => _Page.options,
      _ => null,
    };
    return PopScope(
      canPop: back == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && back != null && !_busy) _navigate(back);
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          centerTitle: false,
          titleSpacing: back == null ? 16 : 0,
          leadingWidth: 72,
          title: Text(title),
          leading: back == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: 16, right: 12),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 44,
                      child: IconButton.outlined(
                        tooltip: 'Kembali',
                        style: IconButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: questBorder),
                        ),
                        onPressed: _busy ? null : () => _navigate(back),
                        icon: _asset('back', 22),
                      ),
                    ),
                  ),
                ),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  SizedBox(
                    height: 2,
                    child: _busy ? const LinearProgressIndicator() : null,
                  ),
                  if (rolePicker)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                      child: _roles(),
                    ),
                  Expanded(
                    child: rolePicker
                        ? PageView(
                            controller: _rolePages,
                            physics: const NeverScrollableScrollPhysics(),
                            children: [
                              for (final panel in [false, true])
                                ExcludeFocus(
                                  excluding: panel != merchant,
                                  child: ExcludeSemantics(
                                    excluding: panel != merchant,
                                    child: IgnorePointer(
                                      ignoring: panel != merchant,
                                      child: _roleContent(panel),
                                    ),
                                  ),
                                ),
                            ],
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                            children: [
                              if (_restoreFailed) ...[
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
                              ] else
                                _credentials(),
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

  Widget _roleContent(bool merchant) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                merchant ? 24 : 16,
                14,
                merchant ? 24 : 16,
                16,
              ),
              sliver: SliverToBoxAdapter(
                child: merchant ? _credentials(merchant: true) : _options(),
              ),
            ),
            if (!merchant)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Text(
                      'Dengan melanjutkan, kamu menyetujui Kebijakan Privasi. '
                      'Fotomu tidak dipublikasikan tanpa persetujuan.',
                      style: _caption.copyWith(color: questMuted),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      if (merchant)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _submitButton('Masuk'),
              TextButton(
                onPressed: _busy ? null : _merchantHelp,
                child: const Text('Butuh bantuan?', style: _buttonText),
              ),
            ],
          ),
        ),
    ],
  );

  void _merchantHelp() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bantuan akun merchant'),
        content: const Text(
          'Hubungi tim Makassar Quest yang mendaftarkan toko kamu untuk '
          'mendapatkan akses atau memulihkan akun.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }
}
