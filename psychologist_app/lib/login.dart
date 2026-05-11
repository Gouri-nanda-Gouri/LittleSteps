import 'package:flutter/material.dart';
import 'package:psychologist_app/google.dart';
import 'package:psychologist_app/signup.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
class _C {
  static const deep = Color(0xFF2D1B5E);
  static const primary = Color(0xFF7B5EA7);
  static const medium = Color(0xFFA688D4);
  static const soft = Color(0xFFD4C4EE);
  static const background = Color(0xFFF0EBF9);
  static const surface = Color(0xFFFFFFFF);
  static const inkDark = Color(0xFF2D1B5E);
  static const inkMuted = Color(0xFF7B6A9A);
  static const rule = Color(0xFFE6DDF5);

  // Semantic
  static const success = Color(0xFF3DAB6E);
  static const error = Color(0xFFCF4A4A);
  static const warning = Color(0xFFCC7722);
}

enum _Status { neutral, success, error, pending }

// ── Login Page ─────────────────────────────────────────────────────────────────
class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> with TickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  bool _loading = false;
  bool _passwordVisible = false;
  String _statusMsg = '';
  _Status _statusType = _Status.neutral;

  // Animations
  late final AnimationController _pageCtrl;
  late final AnimationController _orbCtrl;

  late final Animation<double> _fadeAnim;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _orbAnim;

  // Focus nodes
  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  bool _emailFocused = false;
  bool _passwordFocused = false;

  @override
  void initState() {
    super.initState();

    _pageCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _orbCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);

    _fadeAnim = CurvedAnimation(
      parent: _pageCtrl,
      curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
    );
    _slideAnim = Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: _pageCtrl,
            curve: const Interval(0.1, 0.8, curve: Curves.easeOutCubic),
          ),
        );
    _orbAnim = CurvedAnimation(parent: _orbCtrl, curve: Curves.easeInOut);

    _emailFocus.addListener(
      () => setState(() => _emailFocused = _emailFocus.hasFocus),
    );
    _passwordFocus.addListener(
      () => setState(() => _passwordFocused = _passwordFocus.hasFocus),
    );

    _pageCtrl.forward();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _orbCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    super.dispose();
  }

  // ── Auth ───────────────────────────────────────────────────────────────────
  Future<void> _signIn() async {
    if (_emailCtrl.text.isEmpty || _passwordCtrl.text.isEmpty) {
      _setStatus('Please fill in both fields', _Status.error);
      return;
    }
    setState(() {
      _loading = true;
      _statusMsg = '';
    });

    try {
      final res = await _supabase.auth.signInWithPassword(
        email: _emailCtrl.text.trim(),
        password: _passwordCtrl.text.trim(),
      );
      final user = res.user;
      if (user == null) {
        _setStatus('Sign-in failed. Try again.', _Status.error);
        return;
      }

      final row = await _supabase
          .from('tbl_psychologist')
          .select('psychologist_status')
          .eq('psychologist_id', user.id)
          .maybeSingle();

      if (row == null) {
        await _supabase.auth.signOut();
        _setStatus('Account records not found', _Status.error);
        return;
      }

      final status = (row['psychologist_status'] as num).toInt();
      if (status == 1) {
        _setStatus('Approved! Redirecting…', _Status.success);
        await Future.delayed(const Duration(milliseconds: 800));
        if (mounted)
          Navigator.pushAndRemoveUntil(context, _fade(google()), (_) => false);
      } else if (status == 2) {
        await _supabase.auth.signOut();
        _setStatus('Your account has been declined by admin', _Status.error);
      } else {
        await _supabase.auth.signOut();
        _setStatus('Pending admin approval — check back soon', _Status.pending);
      }
    } on AuthException catch (e) {
      _setStatus(e.message, _Status.error);
    } catch (_) {
      _setStatus('An unexpected error occurred', _Status.error);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setStatus(String msg, _Status type) => setState(() {
    _statusMsg = msg;
    _statusType = type;
  });

  PageRouteBuilder _fade(Widget page) => PageRouteBuilder(
    pageBuilder: (_, a, __) => FadeTransition(opacity: a, child: page),
    transitionDuration: const Duration(milliseconds: 500),
  );

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: _C.background,
      body: Stack(
        children: [
          // Background orbs
          _buildBackground(size),

          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: SlideTransition(
                position: _slideAnim,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 44),
                      _buildHeadline(),
                      const SizedBox(height: 36),
                      _buildForm(),
                      const SizedBox(height: 28),
                      if (_statusMsg.isNotEmpty) ...[
                        _buildStatusBanner(),
                        const SizedBox(height: 20),
                      ],
                      _buildSignInButton(),
                      const SizedBox(height: 32),
                      _buildDivider(),
                      const SizedBox(height: 28),
                      _buildSignUpRow(),
                      const SizedBox(height: 48),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Background Orbs ────────────────────────────────────────────────────────
  Widget _buildBackground(Size size) {
    return AnimatedBuilder(
      animation: _orbAnim,
      builder: (_, __) {
        final t = _orbAnim.value;
        return Stack(
          children: [
            Positioned(
              top: -60 + t * 30,
              right: -80 + t * 20,
              child: _orb(220, _C.medium.withOpacity(0.18)),
            ),
            Positioned(
              top: size.height * 0.35 + t * 20,
              left: -100 + t * 15,
              child: _orb(180, _C.soft.withOpacity(0.35)),
            ),
            Positioned(
              bottom: 40 - t * 20,
              right: size.width * 0.1 + t * 10,
              child: _orb(140, _C.primary.withOpacity(0.10)),
            ),
          ],
        );
      },
    );
  }

  Widget _orb(double size, Color color) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(shape: BoxShape.circle, color: color),
  );

  // ── Headline ───────────────────────────────────────────────────────────────
  Widget _buildHeadline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: const TextStyle(fontFamily: 'serif'),
            children: [
              TextSpan(
                text: 'Welcome\n',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: _C.inkDark,
                  height: 1.05,
                  letterSpacing: -1.5,
                ),
              ),
              TextSpan(
                text: 'back.',
                style: TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w900,
                  color: _C.primary,
                  height: 1.0,
                  letterSpacing: -1.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Login to manage your sessions and clients',
          style: TextStyle(
            color: _C.inkMuted,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ── Form ───────────────────────────────────────────────────────────────────
  Widget _buildForm() {
    return Column(
      children: [
        _buildField(
          controller: _emailCtrl,
          focusNode: _emailFocus,
          isFocused: _emailFocused,
          label: 'Email address',
          icon: Icons.alternate_email_rounded,
          inputType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        _buildField(
          controller: _passwordCtrl,
          focusNode: _passwordFocus,
          isFocused: _passwordFocused,
          label: 'Password',
          icon: Icons.lock_outline_rounded,
          obscure: !_passwordVisible,
          suffix: GestureDetector(
            onTap: () => setState(() => _passwordVisible = !_passwordVisible),
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Icon(
                _passwordVisible
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: _passwordFocused ? _C.primary : _C.inkMuted,
                size: 18,
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Align(alignment: Alignment.centerRight),
      ],
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required bool isFocused,
    required String label,
    required IconData icon,
    TextInputType inputType = TextInputType.text,
    bool obscure = false,
    Widget? suffix,
  }) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        color: isFocused ? _C.surface : _C.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isFocused ? _C.primary : _C.rule,
          width: isFocused ? 1.5 : 1.0,
        ),
        boxShadow: isFocused
            ? [
                BoxShadow(
                  color: _C.primary.withOpacity(0.12),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : [
                BoxShadow(
                  color: _C.soft.withOpacity(0.4),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        keyboardType: inputType,
        obscureText: obscure,
        style: TextStyle(
          color: _C.inkDark,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(
            color: isFocused ? _C.primary : _C.inkMuted,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          floatingLabelStyle: TextStyle(
            color: _C.primary,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
          prefixIcon: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Icon(
              icon,
              color: isFocused ? _C.primary : _C.medium,
              size: 18,
            ),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 50),
          suffixIcon: suffix,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
        ),
      ),
    );
  }

  // ── Status Banner ──────────────────────────────────────────────────────────
  Widget _buildStatusBanner() {
    final (Color bg, Color fg, IconData ic) = switch (_statusType) {
      _Status.success => (
        _C.success.withOpacity(0.08),
        _C.success,
        Icons.check_circle_rounded,
      ),
      _Status.error => (
        _C.error.withOpacity(0.08),
        _C.error,
        Icons.error_rounded,
      ),
      _Status.pending => (
        _C.warning.withOpacity(0.08),
        _C.warning,
        Icons.schedule_rounded,
      ),
      _Status.neutral => (
        _C.soft.withOpacity(0.5),
        _C.inkMuted,
        Icons.info_rounded,
      ),
    };

    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(ic, color: fg, size: 15),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _statusMsg,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Sign-In Button ─────────────────────────────────────────────────────────
  Widget _buildSignInButton() {
    return GestureDetector(
      onTap: _loading ? null : _signIn,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 58,
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: _loading
              ? null
              : const LinearGradient(
                  colors: [_C.deep, Color(0xFF6A4D9C), _C.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: _loading ? _C.soft : null,
          borderRadius: BorderRadius.circular(18),
          boxShadow: _loading
              ? []
              : [
                  BoxShadow(
                    color: _C.deep.withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
        ),
        child: Center(
          child: _loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: _C.primary,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Text(
                      'Login',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ── Divider ────────────────────────────────────────────────────────────────
  Widget _buildDivider() {
    return Row(
      children: [
        Expanded(child: Divider(color: _C.rule, thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Text(
            'or',
            style: TextStyle(
              color: _C.inkMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(child: Divider(color: _C.rule, thickness: 1)),
      ],
    );
  }

  // ── Sign-Up Row ────────────────────────────────────────────────────────────
  Widget _buildSignUpRow() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const Signup()),
      ),
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          color: _C.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _C.rule),
        ),
        child: Center(
          child: RichText(
            text: TextSpan(
              text: 'New psychologist?  ',
              style: TextStyle(
                color: _C.inkMuted,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
              children: [
                TextSpan(
                  text: 'Create an account',
                  style: TextStyle(
                    color: _C.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
