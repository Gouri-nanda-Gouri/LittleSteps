import 'package:flutter/material.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:parent_app/login.dart';

class Landingpage extends StatefulWidget {
  const Landingpage({super.key});

  @override
  State<Landingpage> createState() => _LandingpageState();
}

class _LandingpageState extends State<Landingpage>
    with TickerProviderStateMixin {
  // ── Palette ──────────────────────────────────────────────
  static const Color darkPurple1 = Color(0xFF0F0520);
  static const Color darkPurple2 = Color(0xFF2E1065);
  static const Color darkPurple3 = Color(0xFF4C1D95);
  static const Color midPurple = Color(0xFF7C3AED);
  static const Color lightPurple1 = Color(0xFF8B5CF6);
  static const Color lightPurple2 = Color(0xFFA78BFA);
  static const Color lightPurple3 = Color(0xFFC4B5FD);
  static const Color lightPurple4 = Color(0xFFEDE9FE);

  // ── Controllers ──────────────────────────────────────────
  late AnimationController _pulseController; // logo ring pulse
  late AnimationController _footstepController; // footprint trail
  late AnimationController _contentController; // logo + title entrance
  late AnimationController _dotsController; // loading dots

  // ── Entrance animations ───────────────────────────────────
  late Animation<double> _contentFade;
  late Animation<Offset> _contentSlide;
  late Animation<double> _dotsFade;

  @override
  void initState() {
    super.initState();

    // Pulse ring — repeating
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    // Footsteps trail — plays once over 3 s
    _footstepController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..forward();

    // Content entrance — 900 ms spring
    _contentController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _contentFade = CurvedAnimation(
      parent: _contentController,
      curve: Curves.easeOut,
    );
    _contentSlide =
        Tween<Offset>(begin: const Offset(0, 0.12), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _contentController,
            curve: Curves.easeOutCubic,
          ),
        );

    // Loading dots — delayed fade-in then repeating pulse handled per-dot
    _dotsController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _dotsFade = CurvedAnimation(
      parent: _dotsController,
      curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
    );

    // Kick off entrance after a tiny delay
    Future.delayed(const Duration(milliseconds: 400), () {
      if (mounted) _contentController.forward();
    });
    Future.delayed(const Duration(milliseconds: 2000), () {
      if (mounted) _dotsController.repeat();
    });

    // Navigate to Login after 5 s
    Timer(const Duration(milliseconds: 5000), () {
      if (mounted) {
        Navigator.pushReplacement(
          context,
          PageRouteBuilder(
            pageBuilder: (_, animation, __) => const Login(),
            transitionsBuilder: (_, animation, __, child) =>
                FadeTransition(opacity: animation, child: child),
            transitionDuration: const Duration(milliseconds: 800),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _footstepController.dispose();
    _contentController.dispose();
    _dotsController.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: darkPurple1,
      body: Stack(
        children: [
          // 1. Background gradient
          _buildBackground(size),

          // 2. Ambient glow blobs
          _buildGlowBlob(
            size,
            top: -80,
            right: -80,
            width: 300,
            height: 300,
            color: lightPurple2.withOpacity(0.14),
          ),
          _buildGlowBlob(
            size,
            bottom: 120,
            left: -60,
            width: 240,
            height: 240,
            color: midPurple.withOpacity(0.12),
          ),
          _buildGlowBlob(
            size,
            top: size.height * 0.48,
            right: 10,
            width: 160,
            height: 160,
            color: lightPurple3.withOpacity(0.10),
          ),

          // 3. Star field
          const _StarField(),

          // 4. Footprint trail
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _footstepController,
              builder: (_, __) => CustomPaint(
                painter: _FootprintPainter(
                  progress: _footstepController.value,
                  darkColor: midPurple,
                  lightColor: lightPurple2,
                ),
              ),
            ),
          ),

          // 5. Centered logo + title
          Center(
            child: FadeTransition(
              opacity: _contentFade,
              child: SlideTransition(
                position: _contentSlide,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildLogoRing(),
                    const SizedBox(height: 18),
                    _buildBadge(),
                    const SizedBox(height: 28),
                    _buildTitle(),
                    const SizedBox(height: 14),
                    _buildDivider(),
                    const SizedBox(height: 14),
                    _buildSubtitle(),
                  ],
                ),
              ),
            ),
          ),

          // 6. Loading dots at bottom
          Positioned(
            bottom: 48,
            left: 0,
            right: 0,
            child: FadeTransition(
              opacity: _dotsFade,
              child: _buildLoadingDots(),
            ),
          ),
        ],
      ),
    );
  }

  // ── Logo ring with pulse ──────────────────────────────────
  Widget _buildLogoRing() {
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (_, child) {
        final pulse = math.sin(_pulseController.value * math.pi);
        return Container(
          width: 148,
          height: 148,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: lightPurple2.withOpacity(0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: midPurple.withOpacity(0.4 * (1 - pulse)),
                blurRadius: 0,
                spreadRadius: pulse * 18,
              ),
              BoxShadow(
                color: midPurple.withOpacity(0.12 + 0.10 * pulse),
                blurRadius: 40,
                spreadRadius: 0,
              ),
            ],
          ),
          child: child,
        );
      },
      child: Center(
        child: Container(
          width: 118,
          height: 118,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [darkPurple3, midPurple],
            ),
            boxShadow: [
              BoxShadow(
                color: midPurple.withOpacity(0.55),
                blurRadius: 40,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: const Center(
            child: Text('🌱', style: TextStyle(fontSize: 52)),
          ),
        ),
      ),
    );
  }

  // ── "Child Health" badge ──────────────────────────────────
  Widget _buildBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      decoration: BoxDecoration(
        color: lightPurple1.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: lightPurple2.withOpacity(0.30), width: 1),
      ),
      child: const Text(
        'CHILD HEALTH',
        style: TextStyle(
          fontFamily: 'Nunito',
          fontSize: 9,
          fontWeight: FontWeight.w700,
          letterSpacing: 2.5,
          color: lightPurple3,
        ),
      ),
    );
  }

  // ── "Little Steps." title ─────────────────────────────────
  Widget _buildTitle() {
    return Column(
      children: [
        ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [lightPurple4, lightPurple2, midPurple],
            stops: [0.2, 0.6, 1.0],
          ).createShader(rect),
          child: const Text(
            'Little',
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: 52,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: Colors.white, // masked by shader
              height: 1.0,
            ),
          ),
        ),
        ShaderMask(
          shaderCallback: (rect) => const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [lightPurple3, lightPurple1],
          ).createShader(rect),
          child: const Text(
            'Steps.',
            style: TextStyle(
              fontFamily: 'PlayfairDisplay',
              fontSize: 52,
              fontWeight: FontWeight.w400,
              fontStyle: FontStyle.italic,
              letterSpacing: -0.5,
              color: Colors.white,
              height: 1.0,
            ),
          ),
        ),
      ],
    );
  }

  // ── Thin divider line ─────────────────────────────────────
  Widget _buildDivider() {
    return ShaderMask(
      shaderCallback: (rect) => const LinearGradient(
        colors: [Colors.transparent, midPurple, Colors.transparent],
      ).createShader(rect),
      child: Container(width: 44, height: 1.5, color: Colors.white),
    );
  }

  // ── Subtitle ──────────────────────────────────────────────
  Widget _buildSubtitle() {
    return const Text(
      "Your child's health,\nour priority.",
      textAlign: TextAlign.center,
      style: TextStyle(
        fontFamily: 'Nunito',
        fontSize: 13,
        fontWeight: FontWeight.w300,
        color: Color(0xFF7C6FA0),
        height: 1.7,
        letterSpacing: 0.2,
      ),
    );
  }

  // ── Three pulsing loading dots ────────────────────────────
  Widget _buildLoadingDots() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(
        3,
        (i) => _LoadingDot(
          delay: Duration(milliseconds: i * 250),
          activeColor: lightPurple1,
          inactiveColor: midPurple.withOpacity(0.35),
        ),
      ),
    );
  }

  // ── Background radial gradient ────────────────────────────
  Widget _buildBackground(Size size) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.7, -0.6),
          radius: 1.4,
          colors: [darkPurple2, darkPurple1],
        ),
      ),
    );
  }

  // ── Ambient glow blob helper ──────────────────────────────
  Widget _buildGlowBlob(
    Size size, {
    double? top,
    double? bottom,
    double? left,
    double? right,
    required double width,
    required double height,
    required Color color,
  }) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, Colors.transparent]),
        ),
      ),
    );
  }
}

// ── Star field ────────────────────────────────────────────────

class _StarField extends StatelessWidget {
  const _StarField();

  static const List<_Star> _stars = [
    _Star(x: 0.13, y: 0.10, r: 1.2, o: 0.50),
    _Star(x: 0.89, y: 0.14, r: 0.9, o: 0.45),
    _Star(x: 0.63, y: 0.07, r: 1.4, o: 0.35),
    _Star(x: 0.20, y: 0.26, r: 0.8, o: 0.30),
    _Star(x: 0.84, y: 0.29, r: 1.1, o: 0.40),
    _Star(x: 0.43, y: 0.05, r: 1.0, o: 0.40),
    _Star(x: 0.95, y: 0.48, r: 1.3, o: 0.25),
    _Star(x: 0.06, y: 0.54, r: 0.9, o: 0.30),
    _Star(x: 0.25, y: 0.13, r: 0.7, o: 0.50),
    _Star(x: 0.74, y: 0.22, r: 0.8, o: 0.35),
    _Star(x: 0.51, y: 0.88, r: 1.1, o: 0.20),
    _Star(x: 0.26, y: 0.82, r: 0.8, o: 0.20),
    _Star(x: 0.79, y: 0.78, r: 1.0, o: 0.18),
  ];

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (_, constraints) => CustomPaint(
        size: Size(constraints.maxWidth, constraints.maxHeight),
        painter: _StarPainter(_stars),
      ),
    );
  }
}

class _Star {
  final double x, y, r, o;
  const _Star({
    required this.x,
    required this.y,
    required this.r,
    required this.o,
  });
}

class _StarPainter extends CustomPainter {
  final List<_Star> stars;
  const _StarPainter(this.stars);

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in stars) {
      canvas.drawCircle(
        Offset(s.x * size.width, s.y * size.height),
        s.r,
        Paint()..color = const Color(0xFFC4B5FD).withOpacity(s.o),
      );
    }
  }

  @override
  bool shouldRepaint(_StarPainter old) => false;
}

// ── Footprint painter ─────────────────────────────────────────

class _FootprintPainter extends CustomPainter {
  final double progress;
  final Color darkColor;
  final Color lightColor;

  const _FootprintPainter({
    required this.progress,
    required this.darkColor,
    required this.lightColor,
  });

  static const int _totalSteps = 8;

  @override
  void paint(Canvas canvas, Size size) {
    for (int i = 0; i < _totalSteps; i++) {
      final trigger = i / _totalSteps;
      if (progress <= trigger) continue;

      // Fade from 0.28 down to 0.06 as steps go higher
      final baseOpacity = 0.28 - (i / _totalSteps) * 0.22;
      final color = (i % 2 == 0 ? darkColor : lightColor).withOpacity(
        baseOpacity.clamp(0.05, 0.30),
      );
      final paint = Paint()..color = color;

      // Diagonal path: bottom-left → top-right
      final t = i / (_totalSteps - 1);
      final x = size.width * 0.10 + (size.width * 0.75 * t);
      final y = size.height * 0.93 - (size.height * 0.50 * t);

      // Alternate left / right foot
      final sideOffset = (i % 2 == 0) ? -26.0 : 26.0;

      canvas.save();
      canvas.translate(x + sideOffset, y);
      canvas.rotate(-math.pi / 4);
      canvas.rotate((i % 2 == 0) ? -0.15 : 0.15);

      // Sole
      canvas.drawOval(const Rect.fromLTWH(0, 0, 14, 22), paint);
      // Heel
      canvas.drawOval(const Rect.fromLTWH(2.5, 24, 9, 8), paint);
      // Toes
      for (int j = 0; j < 4; j++) {
        canvas.drawCircle(Offset(j * 3.5 + 0.5, -5), 2.2, paint);
      }

      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FootprintPainter old) => old.progress != progress;
}

// ── Pulsing loading dot ───────────────────────────────────────

class _LoadingDot extends StatefulWidget {
  final Duration delay;
  final Color activeColor;
  final Color inactiveColor;

  const _LoadingDot({
    required this.delay,
    required this.activeColor,
    required this.inactiveColor,
  });

  @override
  State<_LoadingDot> createState() => _LoadingDotState();
}

class _LoadingDotState extends State<_LoadingDot>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    );
    _anim = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
    Future.delayed(widget.delay, () {
      if (mounted) _ctrl.repeat(reverse: true);
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, __) {
        final v = _anim.value;
        return Container(
          width: 7 + v * 2,
          height: 7 + v * 2,
          margin: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.lerp(widget.inactiveColor, widget.activeColor, v),
          ),
        );
      },
    );
  }
}
