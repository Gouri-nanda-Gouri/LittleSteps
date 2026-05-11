import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:parent_app/main.dart';
import 'package:parent_app/sucess.dart';

// ── Palette ────────────────────────────────────────────────────────────────
class AppColors {
  static const Color deep = Color(0xFF2D1B5E);
  static const Color primary = Color(0xFF7B5EA7);
  static const Color medium = Color(0xFFA688D4);
  static const Color soft = Color(0xFFD4C4EE);
  static const Color background = Color(0xFFF0EBF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF2D1B5E);
  static const Color inkMuted = Color(0xFF7B6A9A);
  static const Color rule = Color(0xFFE6DDF5);
}

// ── Screen ─────────────────────────────────────────────────────────────────
class PaymentGatewayScreen extends StatefulWidget {
  final int id;
  final int amt;

  const PaymentGatewayScreen({super.key, required this.id, required this.amt});

  @override
  State<PaymentGatewayScreen> createState() => _PaymentGatewayScreenState();
}

class _PaymentGatewayScreenState extends State<PaymentGatewayScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isProcessing = false;

  final _cardNumber = TextEditingController();
  final _cardName = TextEditingController();
  final _expiry = TextEditingController();
  final _cvv = TextEditingController();

  // ── Checkout ──────────────────────────────────────────────────────────────
  Future<void> _checkout() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isProcessing = true);
    try {
      await supabase
          .from('tbl_appointment')
          .update({
            'payment_status': 1,
            'payment_id': 'TXN${DateTime.now().millisecondsSinceEpoch}',
          })
          .eq('appointment_id', widget.id);

      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => PaymentSuccessPage()),
        );
      }
    } catch (e) {
      debugPrint('Payment error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment failed. Please try again.')),
        );
        setState(() => _isProcessing = false);
      }
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildNav(),
                _buildHeadline(),
                _buildCardVisual(),
                _buildStepTabs(),
                _buildFields(),
                _buildAmountBar(),
                _buildTrustRow(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── Nav ───────────────────────────────────────────────────────────────────
  Widget _buildNav() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Row(
        children: [
          _circleButton(
            onTap: () => Navigator.pop(context),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 16,
              color: AppColors.deep,
            ),
          ),
          const Spacer(),
          Text(
            'CHECKOUT',
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.inkMuted,
              letterSpacing: 1.2,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.surface,
              border: Border.all(color: AppColors.rule, width: 1.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'Step 2/3',
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Headline ──────────────────────────────────────────────────────────────
  Widget _buildHeadline() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PAYMENT DETAILS',
            style: GoogleFonts.outfit(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.medium,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              style: GoogleFonts.playfairDisplay(
                fontSize: 28,
                fontWeight: FontWeight.w700,
                color: AppColors.deep,
                height: 1.2,
              ),
              children: const [
                TextSpan(text: 'Enter your '),
                TextSpan(
                  text: 'card\n',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    color: AppColors.primary,
                  ),
                ),
                TextSpan(text: 'information'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Card Visual ───────────────────────────────────────────────────────────
  Widget _buildCardVisual() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 18),
      child: Transform.rotate(
        angle: -0.026,
        child: Container(
          height: 196,
          decoration: BoxDecoration(
            color: AppColors.deep,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppColors.deep.withOpacity(0.28),
                blurRadius: 50,
                offset: const Offset(0, 20),
              ),
              BoxShadow(
                color: AppColors.deep.withOpacity(0.16),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              children: [
                // Diagonal stripe
                Positioned(
                  right: 0,
                  top: 0,
                  bottom: 0,
                  width: 160,
                  child: CustomPaint(painter: _StripePainter()),
                ),
                // Bottom circle decoration
                Positioned(
                  bottom: -20,
                  left: -20,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.medium.withOpacity(0.12),
                    ),
                  ),
                ),
                // Card content
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Chip
                          Container(
                            width: 42,
                            height: 32,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              gradient: const LinearGradient(
                                colors: [AppColors.soft, AppColors.medium],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(
                                3,
                                (_) => Container(
                                  height: 1,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  color: Colors.white.withOpacity(0.3),
                                ),
                              ),
                            ),
                          ),
                          // FIX: NFC icon now uses CustomPainter instead of negative margins
                          const _NfcIcon(),
                        ],
                      ),
                      const Spacer(),
                      // Card number
                      Text(
                        _cardNumber.text.isEmpty
                            ? 'XXXX  XXXX  XXXX  XXXX'
                            : _cardNumber.text,
                        style: GoogleFonts.spaceMono(
                          fontSize: 16,
                          letterSpacing: 2.8,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _cardMetaItem(
                            'HOLDER',
                            _cardName.text.isEmpty
                                ? 'YOUR NAME'
                                : _cardName.text.toUpperCase(),
                          ),
                          _cardMetaItem(
                            'EXPIRES',
                            _expiry.text.isEmpty ? 'MM/YY' : _expiry.text,
                          ),
                          Text(
                            'Visa',
                            style: GoogleFonts.playfairDisplay(
                              fontStyle: FontStyle.italic,
                              fontSize: 15,
                              color: AppColors.soft.withOpacity(0.7),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _cardMetaItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 9,
            letterSpacing: 1.2,
            color: AppColors.soft.withOpacity(0.6),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: GoogleFonts.outfit(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.white.withOpacity(0.9),
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }

  // ── Step Tabs ─────────────────────────────────────────────────────────────
  Widget _buildStepTabs() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
      child: Row(
        children: [
          _stepTab(AppColors.primary),
          const SizedBox(width: 6),
          _stepTab(AppColors.deep),
          const SizedBox(width: 6),
          _stepTab(AppColors.soft),
        ],
      ),
    );
  }

  Widget _stepTab(Color color) {
    return Expanded(
      child: Container(
        height: 4,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(4),
        ),
      ),
    );
  }

  // ── Fields ────────────────────────────────────────────────────────────────
  Widget _buildFields() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          _floatingField(
            label: 'Card Number',
            controller: _cardNumber,
            hint: '0000  0000  0000  0000',
            mono: true,
            badge: '16 digits',
            keyboardType: TextInputType.number,
            formatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(16),
              _CardFormatter(),
            ],
            validator: (v) {
              if (v == null || v.replaceAll(' ', '').length != 16) {
                return 'Enter valid 16-digit card number';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          _floatingField(
            label: 'Card Holder',
            controller: _cardName,
            hint: 'Full name on card',
            mono: false,
            validator: (v) {
              if (v == null || v.isEmpty) return 'Enter name';
              if (!RegExp(r'^[a-zA-Z ]{3,30}$').hasMatch(v)) {
                return 'Enter valid name';
              }
              return null;
            },
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _floatingField(
                  label: 'Expiry',
                  controller: _expiry,
                  hint: 'MM/YY',
                  mono: true,
                  keyboardType: TextInputType.number,
                  formatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                    _ExpiryFormatter(),
                  ],
                  validator: (v) {
                    if (v == null || v.length != 5) return 'Invalid';
                    final parts = v.split('/');
                    final month = int.parse(parts[0]);
                    final year = int.parse(parts[1]);
                    if (month < 1 || month > 12) return 'Invalid';
                    final now = DateTime.now();
                    final cy = now.year % 100;
                    final cm = now.month;
                    if (year < cy || (year == cy && month < cm)) {
                      return 'Expired';
                    }
                    return null;
                  },
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _floatingField(
                  label: 'CVV',
                  controller: _cvv,
                  hint: '•••',
                  mono: true,
                  badge: '3 digits',
                  obscure: true,
                  keyboardType: TextInputType.number,
                  formatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(3),
                  ],
                  validator: (v) {
                    if (v == null || v.length != 3) return 'Invalid';
                    return null;
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _floatingField({
    required String label,
    required TextEditingController controller,
    required String hint,
    required bool mono,
    String? badge,
    bool obscure = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter> formatters = const [],
    String? Function(String?)? validator,
    void Function(String)? onChanged,
  }) {
    return Stack(
      children: [
        TextFormField(
          controller: controller,
          obscureText: obscure,
          keyboardType: keyboardType,
          inputFormatters: formatters,
          validator: validator,
          onChanged: onChanged,
          style: mono
              ? GoogleFonts.spaceMono(
                  fontSize: 14,
                  color: AppColors.deep,
                  fontWeight: FontWeight.w500,
                )
              : GoogleFonts.outfit(
                  fontSize: 14,
                  color: AppColors.deep,
                  fontWeight: FontWeight.w500,
                ),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: GoogleFonts.outfit(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.1,
              color: AppColors.primary,
            ),
            hintText: hint,
            hintStyle: GoogleFonts.outfit(
              fontSize: 13,
              color: AppColors.soft,
              fontWeight: FontWeight.w400,
            ),
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: EdgeInsets.fromLTRB(
              16,
              22,
              badge != null ? 80 : 16,
              8,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.rule, width: 1.5),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(color: AppColors.rule, width: 1.5),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFFE05C5C),
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: const BorderSide(
                color: Color(0xFFE05C5C),
                width: 1.5,
              ),
            ),
          ),
        ),
        if (badge != null)
          Positioned(
            right: 14,
            top: 0,
            bottom: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badge,
                  style: GoogleFonts.outfit(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.medium,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  // ── Amount Bar ────────────────────────────────────────────────────────────
  Widget _buildAmountBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.deep,
          borderRadius: BorderRadius.circular(20),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'TOTAL DUE',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: AppColors.soft.withOpacity(0.6),
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '₹${widget.amt}',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: -0.2,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _isProcessing ? null : _checkout,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: _isProcessing
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Row(
                        children: [
                          Text(
                            'Pay Now',
                            style: GoogleFonts.outfit(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Trust Row ─────────────────────────────────────────────────────────────
  Widget _buildTrustRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _trustItem(Icons.shield_outlined, 'SSL secured'),
          _trustDot(),
          _trustItem(Icons.lock_outline_rounded, 'PCI DSS'),
          _trustDot(),
          _trustItem(Icons.verified_outlined, 'Verified'),
        ],
      ),
    );
  }

  Widget _trustItem(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 12, color: AppColors.medium),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: AppColors.inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _trustDot() {
    return Container(
      width: 4,
      height: 4,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.soft,
      ),
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  Widget _circleButton({required VoidCallback onTap, required Widget child}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
          border: Border.all(color: AppColors.rule, width: 1.5),
        ),
        child: child,
      ),
    );
  }

  @override
  void dispose() {
    _cardNumber.dispose();
    _cardName.dispose();
    _expiry.dispose();
    _cvv.dispose();
    super.dispose();
  }
}

// ── NFC Icon (FIXED) ──────────────────────────────────────────────────────
// Uses CustomPainter to avoid negative margins inside Column which caused
// the "BOTTOM OVERFLOWED BY 99929 PIXELS" error.
class _NfcIcon extends StatelessWidget {
  const _NfcIcon();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(painter: _NfcPainter()),
    );
  }
}

class _NfcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.soft.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    final cx = size.width;
    final cy = size.height / 2;

    // Draw 3 concentric arcs facing left
    for (final r in [5.0, 9.0, 13.0]) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        -1.2, // ~-69 degrees
        2.4, // ~138 degrees sweep
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_NfcPainter _) => false;
}

// ── Stripe Painter ────────────────────────────────────────────────────────
class _StripePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [AppColors.primary, AppColors.medium],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Offset.zero & size);

    final path = Path()
      ..moveTo(size.width * 0.30, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_StripePainter _) => false;
}

// ── Input Formatters ──────────────────────────────────────────────────────
class _CardFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    var text = next.text.replaceAll(' ', '');
    if (text.length > 16) return old;
    var out = '';
    for (int i = 0; i < text.length; i++) {
      if (i % 4 == 0 && i != 0) out += '  ';
      out += text[i];
    }
    return TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: out.length),
    );
  }
}

class _ExpiryFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue old,
    TextEditingValue next,
  ) {
    var text = next.text.replaceAll('/', '');
    if (text.length > 4) return old;
    if (text.length >= 3) {
      text = '${text.substring(0, 2)}/${text.substring(2)}';
    }
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}
