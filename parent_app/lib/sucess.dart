import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:confetti/confetti.dart';
import 'package:lottie/lottie.dart';
import 'package:parent_app/google.dart';

// ── Palette ────────────────────────────────────────────────────────────────────
class _P {
  static const deep = Color(0xFF2D1B5E);
  static const primary = Color(0xFF7B5EA7);
  static const medium = Color(0xFFA688D4);
  static const soft = Color(0xFFD4C4EE);
  static const background = Color(0xFFF0EBF9);
  static const surface = Color(0xFFFFFFFF);
  static const inkDark = Color(0xFF2D1B5E);
  static const inkMuted = Color(0xFF7B6A9A);
  static const rule = Color(0xFFE6DDF5);
  static const successGreen = Color(0xFF2DB07A);
}

class PaymentSuccessPage extends StatefulWidget {
  @override
  _PaymentSuccessPageState createState() => _PaymentSuccessPageState();
}

class _PaymentSuccessPageState extends State<PaymentSuccessPage>
    with TickerProviderStateMixin {
  late ConfettiController _confettiController;
  late Timer _timer;

  // Ring expand animation
  late AnimationController _ringCtrl;
  late Animation<double> _ringScale;
  late Animation<double> _ringOpacity;

  // Stagger controllers
  late AnimationController _heroCtrl;
  late AnimationController _bodyCtrl;
  late AnimationController _btnCtrl;

  // Floating orbs
  late AnimationController _floatCtrl;

  @override
  void initState() {
    super.initState();

    _confettiController = ConfettiController(
      duration: const Duration(seconds: 7),
    );
    _confettiController.play();
    _timer = Timer(const Duration(seconds: 7), _navigateToHomepage);

    // Ring ripple
    _ringCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _ringScale = Tween<double>(
      begin: 0.4,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _ringCtrl, curve: Curves.elasticOut));
    _ringOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ringCtrl,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    // Hero (lottie + title)
    _heroCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );

    // Body (receipt card)
    _bodyCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );

    // Button
    _btnCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    // Floating orbs
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    // Stagger
    Future.delayed(
      const Duration(milliseconds: 100),
      () => _ringCtrl.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 400),
      () => _heroCtrl.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 850),
      () => _bodyCtrl.forward(),
    );
    Future.delayed(
      const Duration(milliseconds: 1150),
      () => _btnCtrl.forward(),
    );
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _timer.cancel();
    _ringCtrl.dispose();
    _heroCtrl.dispose();
    _bodyCtrl.dispose();
    _btnCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  void _navigateToHomepage() {
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => google()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: _P.background,
      body: Stack(
        children: [
          // ── 1. Full-bleed gradient backdrop ──────────────────────────────
          Positioned.fill(child: CustomPaint(painter: _BackdropPainter())),

          // ── 2. Floating ambient orbs ──────────────────────────────────────
          AnimatedBuilder(
            animation: _floatCtrl,
            builder: (_, __) => Stack(
              children: [
                _AmbientOrb(
                  x: size.width * 0.12,
                  y: size.height * 0.14 + _floatCtrl.value * 22,
                  r: 90,
                  color: _P.medium.withOpacity(0.18),
                ),
                _AmbientOrb(
                  x: size.width * 0.78,
                  y: size.height * 0.22 - _floatCtrl.value * 16,
                  r: 70,
                  color: _P.soft.withOpacity(0.25),
                ),
                _AmbientOrb(
                  x: size.width * 0.65,
                  y: size.height * 0.72 + _floatCtrl.value * 14,
                  r: 100,
                  color: _P.primary.withOpacity(0.10),
                ),
                _AmbientOrb(
                  x: size.width * 0.20,
                  y: size.height * 0.80 - _floatCtrl.value * 18,
                  r: 60,
                  color: _P.soft.withOpacity(0.20),
                ),
              ],
            ),
          ),

          // ── 3. Decorative geometric arcs ─────────────────────────────────
          Positioned.fill(child: CustomPaint(painter: _ArcsPainter())),

          // ── 4. Confetti ───────────────────────────────────────────────────
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality: BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 40,
              gravity: 0.25,
              emissionFrequency: 0.04,
              colors: const [
                _P.primary,
                _P.medium,
                _P.soft,
                Color(0xFFFFD166),
                Color(0xFFFF6B9D),
                Color(0xFF4ECDC4),
              ],
            ),
          ),

          // ── 5. Main scrollable content ────────────────────────────────────
          SafeArea(
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              child: SizedBox(
                height:
                    size.height -
                    MediaQuery.of(context).padding.top -
                    MediaQuery.of(context).padding.bottom,
                child: Column(
                  children: [
                    const Spacer(flex: 2),

                    // ── Ripple rings + Lottie orb ────────────────────────
                    ScaleTransition(
                      scale: _ringScale,
                      child: FadeTransition(
                        opacity: _ringOpacity,
                        child: _LottieHero(floatCtrl: _floatCtrl),
                      ),
                    ),

                    const SizedBox(height: 32),

                    // ── Title block ──────────────────────────────────────
                    _FadeUp(controller: _heroCtrl, child: _TitleBlock()),

                    const Spacer(flex: 1),

                    // ── Receipt card ─────────────────────────────────────
                    _FadeUp(
                      controller: _bodyCtrl,
                      offsetY: 0.25,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: _ReceiptCard(),
                      ),
                    ),

                    const Spacer(flex: 2),

                    // ── CTA button ───────────────────────────────────────
                    _FadeUp(
                      controller: _btnCtrl,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: _HomeButton(onTap: _navigateToHomepage),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // ── Auto-redirect pill ───────────────────────────────
                    _FadeUp(
                      controller: _btnCtrl,
                      child: _CountdownPill(totalSeconds: 7),
                    ),

                    const Spacer(flex: 1),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Sub-widgets
// ══════════════════════════════════════════════════════════════════════════════

// Reusable fade+slide-up wrapper
class _FadeUp extends StatelessWidget {
  final AnimationController controller;
  final Widget child;
  final double offsetY;
  const _FadeUp({
    required this.controller,
    required this.child,
    this.offsetY = 0.18,
  });

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: controller, curve: Curves.easeOut);
    final slide = Tween<Offset>(
      begin: Offset(0, offsetY),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: controller, curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(position: slide, child: child),
    );
  }
}

// Ambient background orb
class _AmbientOrb extends StatelessWidget {
  final double x, y, r;
  final Color color;
  const _AmbientOrb({
    required this.x,
    required this.y,
    required this.r,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Positioned(
    left: x - r,
    top: y - r,
    child: Container(
      width: r * 2,
      height: r * 2,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
    ),
  );
}

// ── Lottie hero with concentric rings ────────────────────────────────────────
class _LottieHero extends StatelessWidget {
  final AnimationController floatCtrl;
  const _LottieHero({required this.floatCtrl});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: floatCtrl,
      builder: (_, __) => Transform.translate(
        offset: Offset(0, -6 + floatCtrl.value * 12),
        child: SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Outer ring
              Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _P.soft.withOpacity(0.6), width: 1),
                  color: _P.soft.withOpacity(0.08),
                ),
              ),
              // Mid ring
              Container(
                width: 176,
                height: 176,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _P.medium.withOpacity(0.5),
                    width: 1,
                  ),
                  color: _P.medium.withOpacity(0.10),
                ),
              ),
              // Inner glow orb
              Container(
                width: 136,
                height: 136,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _P.surface,
                  boxShadow: [
                    BoxShadow(
                      color: _P.primary.withOpacity(0.30),
                      blurRadius: 40,
                      spreadRadius: 8,
                    ),
                    BoxShadow(
                      color: _P.medium.withOpacity(0.20),
                      blurRadius: 20,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: Lottie.asset(
                    'assets/success.json',
                    width: 120,
                    height: 120,
                    repeat: false,
                  ),
                ),
              ),

              // Orbiting dot
              Transform.rotate(
                angle: floatCtrl.value * 2 * pi,
                child: Transform.translate(
                  offset: const Offset(0, -108),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _P.primary,
                      boxShadow: [
                        BoxShadow(
                          color: _P.primary.withOpacity(0.6),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Title block ────────────────────────────────────────────────────────────────
class _TitleBlock extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // "✓  Verified" pill
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
          decoration: BoxDecoration(
            color: _P.successGreen.withOpacity(0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _P.successGreen.withOpacity(0.30),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: _P.successGreen,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Verified',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _P.successGreen,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 14),

        ShaderMask(
          shaderCallback: (bounds) => const LinearGradient(
            colors: [_P.deep, _P.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(bounds),
          child: const Text(
            'Payment\nSuccessful',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 42,
              fontWeight: FontWeight.w800,
              color: Colors.white, // masked
              height: 1.05,
              letterSpacing: -1.5,
            ),
          ),
        ),

        const SizedBox(height: 10),

        Text(
          'Your transaction was processed\nsecurely and confirmed.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14,
            color: _P.inkMuted,
            height: 1.55,
            letterSpacing: 0.1,
          ),
        ),
      ],
    );
  }
}

// ── Receipt card ───────────────────────────────────────────────────────────────
class _ReceiptCard extends StatelessWidget {
  String get _date {
    final now = DateTime.now();
    const m = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${m[now.month - 1]} ${now.day}, ${now.year}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: _P.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _P.rule, width: 1),
        boxShadow: [
          BoxShadow(
            color: _P.deep.withOpacity(0.07),
            blurRadius: 32,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        children: [
          // Colored header strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_P.deep, _P.primary],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(23),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_rounded,
                  color: Colors.white60,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  'Transaction Receipt',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'PAID',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Rows
          _Row(
            icon: Icons.tag_rounded,
            label: 'Transaction ID',
            value: '#TXN-2894-OKPX',
          ),
          _Divider(),
          _Row(icon: Icons.calendar_today_rounded, label: 'Date', value: _date),
          _Divider(),
          _Row(
            icon: Icons.verified_rounded,
            label: 'Status',
            value: 'Confirmed',
            valueColor: _P.successGreen,
          ),
          _Divider(),
          _Row(
            icon: Icons.lock_outline_rounded,
            label: 'Security',
            value: 'End-to-end encrypted',
          ),

          // Dashed separator + amount
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: CustomPaint(
              size: const Size(double.infinity, 1),
              painter: _DashedLinePainter(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 18),
            child: Row(
              children: [
                Text(
                  'Total paid',
                  style: TextStyle(fontSize: 13, color: _P.inkMuted),
                ),
                const Spacer(),
                ShaderMask(
                  shaderCallback: (b) => const LinearGradient(
                    colors: [_P.deep, _P.primary],
                  ).createShader(b),
                  child: const Text(
                    '₹ 1,200.00',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    child: Row(
      children: [
        Icon(icon, size: 15, color: _P.medium),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(fontSize: 13, color: _P.inkMuted)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: valueColor ?? _P.inkDark,
            letterSpacing: 0.1,
          ),
        ),
      ],
    ),
  );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, color: _P.rule, indent: 20, endIndent: 20);
}

// ── Home button ────────────────────────────────────────────────────────────────
class _HomeButton extends StatefulWidget {
  final VoidCallback onTap;
  const _HomeButton({required this.onTap});
  @override
  State<_HomeButton> createState() => _HomeButtonState();
}

class _HomeButtonState extends State<_HomeButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [_P.deep, _P.primary],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: _P.primary.withOpacity(0.45),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.home_rounded, color: Colors.white70, size: 20),
              SizedBox(width: 10),
              Text(
                'Back to Home',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
              SizedBox(width: 10),
              Icon(
                Icons.arrow_forward_ios_rounded,
                color: Colors.white70,
                size: 14,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Countdown pill ─────────────────────────────────────────────────────────────
class _CountdownPill extends StatefulWidget {
  final int totalSeconds;
  const _CountdownPill({required this.totalSeconds});
  @override
  State<_CountdownPill> createState() => _CountdownPillState();
}

class _CountdownPillState extends State<_CountdownPill> {
  late int _remaining;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _remaining = widget.totalSeconds;
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _remaining--);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text(
      'Redirecting in ${_remaining.clamp(0, widget.totalSeconds)}s…',
      style: TextStyle(
        fontSize: 12,
        color: _P.inkMuted.withOpacity(0.7),
        letterSpacing: 0.2,
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════════
// Custom Painters
// ══════════════════════════════════════════════════════════════════════════════

class _BackdropPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Soft radial from top-center
    final paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.55),
        radius: 1.1,
        colors: [_P.soft.withOpacity(0.55), _P.background, _P.background],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);

    // Bottom accent arc
    final arcPaint = Paint()
      ..color = _P.deep.withOpacity(0.06)
      ..style = PaintingStyle.fill;
    final arcPath = Path()
      ..moveTo(0, size.height * 0.82)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height * 0.70,
        size.width,
        size.height * 0.82,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(arcPath, arcPaint);

    // Subtle dot grid
    final dotPaint = Paint()
      ..color = _P.rule.withOpacity(0.7)
      ..style = PaintingStyle.fill;
    const spacing = 26.0;
    for (double x = spacing; x < size.width; x += spacing) {
      for (double y = spacing; y < size.height * 0.65; y += spacing) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _ArcsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;

    // Top-right decorative arc cluster
    for (int i = 0; i < 4; i++) {
      paint.color = _P.medium.withOpacity(0.10 + i * 0.04);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(size.width + 20, -20),
          width: 180.0 + i * 50,
          height: 180.0 + i * 50,
        ),
        pi * 0.6,
        pi * 0.55,
        false,
        paint,
      );
    }

    // Bottom-left decorative arc cluster
    for (int i = 0; i < 3; i++) {
      paint.color = _P.primary.withOpacity(0.07 + i * 0.03);
      canvas.drawArc(
        Rect.fromCenter(
          center: Offset(-20, size.height + 20),
          width: 160.0 + i * 40,
          height: 160.0 + i * 40,
        ),
        -pi * 0.3,
        pi * 0.5,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_) => false;
}

class _DashedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = _P.rule
      ..strokeWidth = 1;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(Offset(x, 0), Offset(x + 6, 0), paint);
      x += 12;
    }
  }

  @override
  bool shouldRepaint(_) => false;
}
