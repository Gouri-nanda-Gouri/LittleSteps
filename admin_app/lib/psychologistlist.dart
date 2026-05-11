import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/theme_provider.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  PSYCHOLOGIST LIST
//  Fully wired to your existing AdminTheme / AdminThemeMixin from theme_provider.dart
//  Calls: AdminTheme.instance.toggle()  ← triggered by dashboard toggle
//  Reads: t.bg  t.surface  t.surfaceAlt  t.border  t.text  t.sub  t.darkMode
//         AdminTheme.accent / .green / .red / .amber  (static consts)
// ─────────────────────────────────────────────────────────────────────────────

// Shorthand so every widget can reach the singleton cleanly
AdminTheme get _t => AdminTheme.instance;

class Psychologistlist extends StatefulWidget {
  const Psychologistlist({super.key});

  @override
  State<Psychologistlist> createState() => _PsychologistlistState();
}

class _PsychologistlistState extends State<Psychologistlist>
    with AdminThemeMixin, SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  late TabController _tabController;

  List<Map<String, dynamic>> _psychologists = [];
  bool _isLoading = true;
  String _search = '';

  static const int sPending = 0;
  static const int sAccepted = 1;
  static const int sRejected = 2;

  AdminTheme get t => AdminTheme.instance;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _fetch();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Supabase ───────────────────────────────────────────────────────────────
  Future<void> _fetch() async {
    setState(() => _isLoading = true);
    try {
      final data = await _supabase
          .from('tbl_psychologist')
          .select()
          .order('created_at', ascending: false);
      setState(() {
        _psychologists = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _snack('Failed to load: $e', AdminTheme.red);
    }
  }

  Future<void> _updateStatus(dynamic id, int status, String name) async {
    try {
      await _supabase
          .from('tbl_psychologist')
          .update({'psychologist_status': status})
          .eq('psychologist_id', id);
      _snack(
        status == sAccepted ? '✓ $name approved' : '✕ $name rejected',
        status == sAccepted ? AdminTheme.green : AdminTheme.red,
      );
      _fetch();
    } catch (e) {
      _snack('Error: $e', AdminTheme.red);
    }
  }

  Future<void> _delete(dynamic id, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _DeleteDialog(name: name),
    );
    if (ok != true) return;
    try {
      await _supabase
          .from('tbl_psychologist')
          .delete()
          .eq('psychologist_id', id);
      _snack('$name removed', AdminTheme.red);
      _fetch();
    } catch (e) {
      _snack('Error: $e', AdminTheme.red);
    }
  }

  // ── View Proof ─────────────────────────────────────────────────────────────
  void _viewProof(Map<String, dynamic> data) {
    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (_) => _ProofViewerDialog(data: data),
    );
  }

  void _snack(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
        ),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(20),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ── Filtering ──────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> _filtered(int tab) {
    return _psychologists.where((p) {
      final s = (p['psychologist_status'] as num?)?.toInt() ?? 0;
      final tabOk = tab == 0
          ? s == sPending
          : (s == sAccepted || s == sRejected);
      if (!tabOk) return false;
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return (p['psychologist_name'] ?? '').toLowerCase().contains(q) ||
          (p['psychologist_email'] ?? '').toLowerCase().contains(q) ||
          (p['psychologist_qualification'] ?? '').toLowerCase().contains(q);
    }).toList();
  }

  int get _pendingCount => _psychologists
      .where((p) => (p['psychologist_status'] as num?)?.toInt() == sPending)
      .length;
  int get _acceptedCount => _psychologists
      .where((p) => (p['psychologist_status'] as num?)?.toInt() == sAccepted)
      .length;
  int get _rejectedCount => _psychologists
      .where((p) => (p['psychologist_status'] as num?)?.toInt() == sRejected)
      .length;

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(),
          _buildTabStrip(),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [0, 1].map((tab) {
                if (_isLoading) {
                  return Center(
                    child: CircularProgressIndicator(
                      color: AdminTheme.accent,
                      strokeWidth: 2,
                    ),
                  );
                }
                final list = _filtered(tab);
                if (list.isEmpty) {
                  return _EmptyState(tab: tab, hasSearch: _search.isNotEmpty);
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(28, 20, 28, 28),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _PsychCard(
                    data: list[i],
                    index: i,
                    onAccept: () => _updateStatus(
                      list[i]['psychologist_id'],
                      sAccepted,
                      list[i]['psychologist_name'] ?? '',
                    ),
                    onReject: () => _updateStatus(
                      list[i]['psychologist_id'],
                      sRejected,
                      list[i]['psychologist_name'] ?? '',
                    ),
                    onRestore: () => _updateStatus(
                      list[i]['psychologist_id'],
                      sAccepted,
                      list[i]['psychologist_name'] ?? '',
                    ),
                    onRevoke: () => _updateStatus(
                      list[i]['psychologist_id'],
                      sRejected,
                      list[i]['psychologist_name'] ?? '',
                    ),
                    onDelete: () => _delete(
                      list[i]['psychologist_id'],
                      list[i]['psychologist_name'] ?? '',
                    ),
                    onViewProof: () => _viewProof(list[i]),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ── Header ─────────────────────────────────────────────────────────────────
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 20, 28, 20),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AdminTheme.accent,
                      AdminTheme.accent.withOpacity(0.7),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AdminTheme.accent.withOpacity(0.35),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.shield_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Psychologist Approvals',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Manage practitioner verification & access',
                    style: TextStyle(color: t.sub, fontSize: 13),
                  ),
                ],
              ),
              const Spacer(),
              SizedBox(
                width: 260,
                height: 40,
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  style: TextStyle(color: t.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: 'Search name, email, qualification…',
                    hintStyle: TextStyle(color: t.sub, fontSize: 13),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: t.sub,
                      size: 18,
                    ),
                    filled: true,
                    fillColor: t.surfaceAlt,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(color: t.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide(
                        color: AdminTheme.accent,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Tooltip(
                message: 'Refresh',
                child: InkWell(
                  onTap: _fetch,
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      border: Border.all(color: t.border),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.refresh_rounded, color: t.sub, size: 18),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _StatChip(
                label: 'Pending Review',
                count: _pendingCount,
                color: AdminTheme.amber,
                icon: Icons.hourglass_top_rounded,
              ),
              const SizedBox(width: 10),
              _StatChip(
                label: 'Active Members',
                count: _acceptedCount,
                color: AdminTheme.green,
                icon: Icons.verified_rounded,
              ),
              const SizedBox(width: 10),
              _StatChip(
                label: 'Rejected',
                count: _rejectedCount,
                color: AdminTheme.red,
                icon: Icons.cancel_outlined,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Tab Strip ──────────────────────────────────────────────────────────────
  Widget _buildTabStrip() {
    return Container(
      color: t.surface,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: TabBar(
        controller: _tabController,
        labelColor: AdminTheme.accent,
        unselectedLabelColor: t.sub,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 13,
        ),
        indicatorColor: AdminTheme.accent,
        indicatorWeight: 2.5,
        indicatorSize: TabBarIndicatorSize.label,
        dividerColor: t.border,
        tabs: [
          Tab(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('New Sign-ups'),
                if (_pendingCount > 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AdminTheme.amber,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$_pendingCount',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const Tab(text: 'Member Directory'),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  STAT CHIP
// ─────────────────────────────────────────────────────────────────────────────
class _StatChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;

  const _StatChip({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: _t.darkMode
              ? color.withOpacity(0.12)
              : color.withOpacity(0.09),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 15),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: color.withOpacity(0.75),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  PSYCHOLOGIST CARD
// ─────────────────────────────────────────────────────────────────────────────
class _PsychCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final int index;
  final VoidCallback onAccept, onReject, onRestore, onRevoke, onDelete;
  final VoidCallback onViewProof;

  const _PsychCard({
    required this.data,
    required this.index,
    required this.onAccept,
    required this.onReject,
    required this.onRestore,
    required this.onRevoke,
    required this.onDelete,
    required this.onViewProof,
  });

  @override
  State<_PsychCard> createState() => _PsychCardState();
}

class _PsychCardState extends State<_PsychCard> with AdminThemeMixin {
  bool _hovered = false;

  AdminTheme get t => AdminTheme.instance;

  static const _avatarPalette = [
    [Color(0xFF7C6FFF), Color(0xFF5A50CC)],
    [Color(0xFF10B981), Color(0xFF0A7A5A)],
    [Color(0xFFF59E0B), Color(0xFFB87A08)],
    [Color(0xFF3B82F6), Color(0xFF1E5EC2)],
    [Color(0xFFEF4444), Color(0xFFAA2222)],
  ];

  Color get _statusColor {
    final s = (widget.data['psychologist_status'] as num?)?.toInt() ?? 0;
    return s == 1
        ? AdminTheme.green
        : (s == 2 ? AdminTheme.red : AdminTheme.amber);
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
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
      return '${m[dt.month - 1]} ${dt.day}, ${dt.year}';
    } catch (_) {
      return iso.length >= 10 ? iso.substring(0, 10) : iso;
    }
  }

  /// Returns true if the psychologist has any proof document uploaded.
  bool get _hasProof {
    final d = widget.data;
    final proof =
        d['psychologist_proof'] ??
        d['proof_url'] ??
        d['certificate_url'] ??
        d['document_url'] ??
        '';
    return proof.toString().trim().isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    final name = d['psychologist_name'] ?? 'Unknown';
    final email = d['psychologist_email'] ?? '—';
    final qual = d['psychologist_qualification'] ?? 'Not specified';
    final phone = d['psychologist_phone'] ?? d['phone'] ?? '';
    final status = (d['psychologist_status'] as num?)?.toInt() ?? 0;
    final joined = d['created_at'] != null
        ? _formatDate(d['created_at'].toString())
        : '—';
    final initials = name
        .trim()
        .split(' ')
        .take(2)
        .map((w) => w.isNotEmpty ? w[0].toUpperCase() : '')
        .join();
    final avatarColors = _avatarPalette[widget.index % _avatarPalette.length];

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered ? _statusColor.withOpacity(0.5) : t.border,
            width: _hovered ? 1.5 : 1,
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: _statusColor.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withOpacity(t.darkMode ? 0.25 : 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          children: [
            // ── Left status accent strip ────────────────────────────────────
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 4,
              height: 90,
              decoration: BoxDecoration(
                color: _hovered ? _statusColor : _statusColor.withOpacity(0.45),
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(14),
                  bottomLeft: Radius.circular(14),
                ),
              ),
            ),

            // ── Main content ────────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    // Gradient avatar
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [avatarColors[0], avatarColors[1]],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: avatarColors[0].withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Center(
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Name + meta
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                name,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(width: 10),
                              _StatusPill(status: status),
                            ],
                          ),
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 14,
                            runSpacing: 4,
                            children: [
                              _Meta(Icons.school_outlined, qual),
                              _Meta(Icons.mail_outline_rounded, email),
                              if (phone.isNotEmpty)
                                _Meta(Icons.phone_outlined, phone),
                              _Meta(
                                Icons.calendar_today_outlined,
                                'Joined $joined',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 16),

                    // ── View Proof button + Action buttons ──────────────────
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // View Proof button — always visible, dimmed if no proof
                        _ViewProofBtn(
                          hasProof: _hasProof,
                          onTap: _hasProof ? widget.onViewProof : null,
                        ),
                        const SizedBox(height: 8),
                        _Actions(
                          status: status,
                          onAccept: widget.onAccept,
                          onReject: widget.onReject,
                          onRestore: widget.onRestore,
                          onRevoke: widget.onRevoke,
                          onDelete: widget.onDelete,
                        ),
                      ],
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
}

// ─────────────────────────────────────────────────────────────────────────────
//  VIEW PROOF BUTTON
// ─────────────────────────────────────────────────────────────────────────────
class _ViewProofBtn extends StatefulWidget {
  final bool hasProof;
  final VoidCallback? onTap;

  const _ViewProofBtn({required this.hasProof, this.onTap});

  @override
  State<_ViewProofBtn> createState() => _ViewProofBtnState();
}

class _ViewProofBtnState extends State<_ViewProofBtn> with AdminThemeMixin {
  bool _hovered = false;
  AdminTheme get t => AdminTheme.instance;

  @override
  Widget build(BuildContext context) {
    const proofColor = Color(
      0xFF7C6FFF,
    ); // accent-family, matches AdminTheme.accent
    final active = widget.hasProof;

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      cursor: active ? SystemMouseCursors.click : SystemMouseCursors.forbidden,
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: active
                ? (t.darkMode
                      ? proofColor.withOpacity(_hovered ? 0.22 : 0.12)
                      : proofColor.withOpacity(_hovered ? 0.16 : 0.08))
                : t.surfaceAlt,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: active ? proofColor.withOpacity(0.35) : t.border,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                active
                    ? Icons.workspace_premium_rounded
                    : Icons.workspace_premium_outlined,
                size: 13,
                color: active ? proofColor : t.sub,
              ),
              const SizedBox(width: 5),
              Text(
                active ? 'View Proof' : 'No Proof',
                style: TextStyle(
                  color: active ? proofColor : t.sub,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  PROOF VIEWER DIALOG
// ─────────────────────────────────────────────────────────────────────────────
class _ProofViewerDialog extends StatefulWidget {
  final Map<String, dynamic> data;

  const _ProofViewerDialog({required this.data});

  @override
  State<_ProofViewerDialog> createState() => _ProofViewerDialogState();
}

class _ProofViewerDialogState extends State<_ProofViewerDialog>
    with AdminThemeMixin {
  AdminTheme get t => AdminTheme.instance;

  /// Collects all proof-related fields from the psychologist record.
  /// Adjust the field names to match your actual Supabase columns.
  List<_ProofEntry> get _proofs {
    final d = widget.data;
    final entries = <_ProofEntry>[];

    // Primary proof / certificate
    final main = (d['psychologist_proof'] ?? d['proof_url'] ?? '')
        .toString()
        .trim();
    if (main.isNotEmpty) {
      entries.add(_ProofEntry(label: 'Qualification Certificate', url: main));
    }

    // Additional documents — add more field checks as needed
    final cert = (d['certificate_url'] ?? '').toString().trim();
    if (cert.isNotEmpty && cert != main) {
      entries.add(_ProofEntry(label: 'Certificate', url: cert));
    }

    final doc = (d['document_url'] ?? '').toString().trim();
    if (doc.isNotEmpty && doc != main && doc != cert) {
      entries.add(_ProofEntry(label: 'Supporting Document', url: doc));
    }

    final license = (d['license_url'] ?? d['psychologist_license'] ?? '')
        .toString()
        .trim();
    if (license.isNotEmpty) {
      entries.add(_ProofEntry(label: 'License', url: license));
    }

    return entries;
  }

  int _selectedIndex = 0;

  bool _isImage(String url) {
    final lower = url.toLowerCase().split('?').first;
    return lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.png') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp');
  }

  bool _isPdf(String url) {
    return url.toLowerCase().split('?').first.endsWith('.pdf');
  }

  String _fileName(String url) {
    try {
      final decoded = Uri.decodeFull(url);
      final parts = decoded.split('/');
      final name = parts.last.split('?').first;
      return name.isEmpty ? 'Document' : name;
    } catch (_) {
      return 'Document';
    }
  }

  @override
  Widget build(BuildContext context) {
    final proofs = _proofs;
    final name = widget.data['psychologist_name'] ?? 'Psychologist';
    final qual = widget.data['psychologist_qualification'] ?? '';

    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(40),
        child: Container(
          width: 780,
          constraints: const BoxConstraints(maxHeight: 640),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(t.darkMode ? 0.5 : 0.18),
                blurRadius: 40,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: Column(
            children: [
              // ── Dialog Header ────────────────────────────────────────────
              Container(
                padding: const EdgeInsets.fromLTRB(24, 20, 20, 20),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: t.border)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF7C6FFF), Color(0xFF5A50CC)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Verification Documents',
                            style: TextStyle(
                              color: t.text,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$name${qual.isNotEmpty ? ' · $qual' : ''}',
                            style: TextStyle(color: t.sub, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    // Close button
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: t.surfaceAlt,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: t.border),
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          color: t.sub,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Body ─────────────────────────────────────────────────────
              Expanded(
                child: proofs.isEmpty
                    ? _NoProofState()
                    : Row(
                        children: [
                          // Sidebar: document list (shown only if >1 proof)
                          if (proofs.length > 1)
                            Container(
                              width: 210,
                              decoration: BoxDecoration(
                                border: Border(
                                  right: BorderSide(color: t.border),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      16,
                                      16,
                                      10,
                                    ),
                                    child: Text(
                                      'Documents (${proofs.length})',
                                      style: TextStyle(
                                        color: t.sub,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: ListView.builder(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      itemCount: proofs.length,
                                      itemBuilder: (_, i) {
                                        final selected = i == _selectedIndex;
                                        return GestureDetector(
                                          onTap: () => setState(
                                            () => _selectedIndex = i,
                                          ),
                                          child: AnimatedContainer(
                                            duration: const Duration(
                                              milliseconds: 130,
                                            ),
                                            margin: const EdgeInsets.only(
                                              bottom: 4,
                                            ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: selected
                                                  ? const Color(
                                                      0xFF7C6FFF,
                                                    ).withOpacity(
                                                      t.darkMode ? 0.2 : 0.1,
                                                    )
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(9),
                                              border: selected
                                                  ? Border.all(
                                                      color: const Color(
                                                        0xFF7C6FFF,
                                                      ).withOpacity(0.4),
                                                    )
                                                  : null,
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  _isPdf(proofs[i].url)
                                                      ? Icons
                                                            .picture_as_pdf_rounded
                                                      : _isImage(proofs[i].url)
                                                      ? Icons.image_rounded
                                                      : Icons
                                                            .insert_drive_file_rounded,
                                                  size: 14,
                                                  color: selected
                                                      ? const Color(0xFF7C6FFF)
                                                      : t.sub,
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Text(
                                                    proofs[i].label,
                                                    style: TextStyle(
                                                      color: selected
                                                          ? const Color(
                                                              0xFF7C6FFF,
                                                            )
                                                          : t.text,
                                                      fontSize: 12,
                                                      fontWeight: selected
                                                          ? FontWeight.w700
                                                          : FontWeight.w500,
                                                    ),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ],
                              ),
                            ),

                          // Main viewer area
                          Expanded(
                            child: _ProofViewer(
                              proof: proofs[_selectedIndex],
                              isImage: _isImage(proofs[_selectedIndex].url),
                              isPdf: _isPdf(proofs[_selectedIndex].url),
                              fileName: _fileName(proofs[_selectedIndex].url),
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Simple data holder for a proof document entry.
class _ProofEntry {
  final String label;
  final String url;
  const _ProofEntry({required this.label, required this.url});
}

// ─────────────────────────────────────────────────────────────────────────────
//  PROOF VIEWER  (image inline / PDF open-in-browser / generic link)
// ─────────────────────────────────────────────────────────────────────────────
class _ProofViewer extends StatelessWidget {
  final _ProofEntry proof;
  final bool isImage;
  final bool isPdf;
  final String fileName;

  const _ProofViewer({
    required this.proof,
    required this.isImage,
    required this.isPdf,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Column(
        children: [
          // Toolbar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: _t.surfaceAlt,
              border: Border(bottom: BorderSide(color: _t.border)),
            ),
            child: Row(
              children: [
                Icon(
                  isPdf
                      ? Icons.picture_as_pdf_rounded
                      : isImage
                      ? Icons.image_rounded
                      : Icons.insert_drive_file_rounded,
                  color: _t.sub,
                  size: 15,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    fileName,
                    style: TextStyle(
                      color: _t.text,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                // Open in browser button
                _ToolbarBtn(
                  icon: Icons.open_in_new_rounded,
                  label: 'Open',
                  onTap: () => _launchUrl(proof.url),
                ),
                const SizedBox(width: 8),
                _ToolbarBtn(
                  icon: Icons.download_rounded,
                  label: 'Download',
                  onTap: () => _launchUrl(
                    proof.url.contains('?')
                        ? '${proof.url}&download=true'
                        : '${proof.url}?download=true',
                  ),
                ),
              ],
            ),
          ),

          // Content area
          Expanded(
            child: isImage
                ? _ImageView(url: proof.url)
                : _DocumentPlaceholder(
                    isPdf: isPdf,
                    url: proof.url,
                    fileName: fileName,
                  ),
          ),
        ],
      ),
    );
  }

  void _launchUrl(String url) {
    // Use url_launcher if available in your project:
    // launchUrl(Uri.parse(url));
    //
    // Fallback: no-op. Wire up url_launcher or your router here.
    debugPrint('Opening: $url');
  }
}

class _ToolbarBtn extends StatefulWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ToolbarBtn({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  State<_ToolbarBtn> createState() => _ToolbarBtnState();
}

class _ToolbarBtnState extends State<_ToolbarBtn> with AdminThemeMixin {
  bool _hovered = false;
  AdminTheme get t => AdminTheme.instance;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: _hovered ? t.border : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: t.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(widget.icon, size: 12, color: t.sub),
              const SizedBox(width: 5),
              Text(
                widget.label,
                style: TextStyle(
                  color: t.sub,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Displays an image from a URL with zoom support.
class _ImageView extends StatefulWidget {
  final String url;
  const _ImageView({required this.url});

  @override
  State<_ImageView> createState() => _ImageViewState();
}

class _ImageViewState extends State<_ImageView> {
  final TransformationController _controller = TransformationController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Stack(
        children: [
          InteractiveViewer(
            transformationController: _controller,
            minScale: 0.5,
            maxScale: 5.0,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Image.network(
                  widget.url,
                  fit: BoxFit.contain,
                  loadingBuilder: (_, child, progress) {
                    if (progress == null) return child;
                    return Center(
                      child: CircularProgressIndicator(
                        value: progress.expectedTotalBytes != null
                            ? progress.cumulativeBytesLoaded /
                                  progress.expectedTotalBytes!
                            : null,
                        color: AdminTheme.accent,
                        strokeWidth: 2,
                      ),
                    );
                  },
                  errorBuilder: (_, __, ___) => _ImageError(),
                ),
              ),
            ),
          ),
          // Reset zoom button
          Positioned(
            bottom: 16,
            right: 16,
            child: Tooltip(
              message: 'Reset zoom',
              child: GestureDetector(
                onTap: () => _controller.value = Matrix4.identity(),
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: _t.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _t.border),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.08),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.fit_screen_rounded,
                    color: _t.sub,
                    size: 16,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageError extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.broken_image_rounded, color: _t.sub, size: 40),
          const SizedBox(height: 10),
          Text(
            'Could not load image',
            style: TextStyle(color: _t.sub, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// For PDFs and unknown file types: show a friendly placeholder with an Open button.
class _DocumentPlaceholder extends StatelessWidget {
  final bool isPdf;
  final String url;
  final String fileName;

  const _DocumentPlaceholder({
    required this.isPdf,
    required this.url,
    required this.fileName,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: isPdf ? AdminTheme.red.withOpacity(0.08) : _t.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isPdf ? AdminTheme.red.withOpacity(0.2) : _t.border,
                ),
              ),
              child: Icon(
                isPdf
                    ? Icons.picture_as_pdf_rounded
                    : Icons.insert_drive_file_rounded,
                color: isPdf ? AdminTheme.red : _t.sub,
                size: 36,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              fileName,
              style: TextStyle(
                color: _t.text,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              isPdf
                  ? 'PDF preview is not available inline.\nUse the Open button above to view in your browser.'
                  : 'Preview not available for this file type.\nUse the Open button above to view.',
              style: TextStyle(color: _t.sub, fontSize: 12, height: 1.6),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            GestureDetector(
              onTap: () {
                // launchUrl(Uri.parse(url));
                debugPrint('Opening: $url');
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: isPdf
                      ? AdminTheme.red.withOpacity(0.09)
                      : AdminTheme.accent.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isPdf
                        ? AdminTheme.red.withOpacity(0.3)
                        : AdminTheme.accent.withOpacity(0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 14,
                      color: isPdf ? AdminTheme.red : AdminTheme.accent,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Open in Browser',
                      style: TextStyle(
                        color: isPdf ? AdminTheme.red : AdminTheme.accent,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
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
}

/// Shown inside the dialog when no proof documents are found at all.
class _NoProofState extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _t.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(Icons.folder_off_rounded, color: _t.sub, size: 32),
            ),
            const SizedBox(height: 16),
            Text(
              'No documents uploaded',
              style: TextStyle(
                color: _t.text,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'This practitioner has not uploaded any proof documents yet.',
              style: TextStyle(color: _t.sub, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  STATUS PILL
// ─────────────────────────────────────────────────────────────────────────────
class _StatusPill extends StatelessWidget {
  final int status;
  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      1 => ('Approved', AdminTheme.green),
      2 => ('Rejected', AdminTheme.red),
      _ => ('Pending', AdminTheme.amber),
    };
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: _t.darkMode ? color.withOpacity(0.15) : color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  META ROW ITEM
// ─────────────────────────────────────────────────────────────────────────────
class _Meta extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Meta(this.icon, this.text);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: _t.sub),
          const SizedBox(width: 4),
          Text(text, style: TextStyle(color: _t.sub, fontSize: 12)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  ACTION BUTTONS
// ─────────────────────────────────────────────────────────────────────────────
class _Actions extends StatelessWidget {
  final int status;
  final VoidCallback onAccept, onReject, onRestore, onRevoke, onDelete;

  const _Actions({
    required this.status,
    required this.onAccept,
    required this.onReject,
    required this.onRestore,
    required this.onRevoke,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      0 => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Btn(
            'Approve',
            Icons.check_rounded,
            AdminTheme.green,
            filled: true,
            onTap: onAccept,
          ),
          const SizedBox(width: 8),
          _Btn('Reject', Icons.close_rounded, AdminTheme.red, onTap: onReject),
        ],
      ),
      2 => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Btn(
            'Reinstate',
            Icons.restore_rounded,
            AdminTheme.green,
            onTap: onRestore,
          ),
          const SizedBox(width: 8),
          _Btn(
            'Delete',
            Icons.delete_outline_rounded,
            AdminTheme.red,
            onTap: onDelete,
          ),
        ],
      ),
      _ => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Btn(
            'Revoke',
            Icons.block_rounded,
            AdminTheme.amber,
            onTap: onRevoke,
          ),
          const SizedBox(width: 8),
          _Btn(
            'Delete',
            Icons.delete_outline_rounded,
            AdminTheme.red,
            onTap: onDelete,
          ),
        ],
      ),
    };
  }
}

class _Btn extends StatefulWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool filled;
  final VoidCallback onTap;

  const _Btn(
    this.label,
    this.icon,
    this.color, {
    this.filled = false,
    required this.onTap,
  });

  @override
  State<_Btn> createState() => _BtnState();
}

class _BtnState extends State<_Btn> with AdminThemeMixin {
  bool _hovered = false;
  AdminTheme get t => AdminTheme.instance;

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final bgColor = widget.filled
        ? (t.darkMode ? c.withOpacity(_hovered ? 1.0 : 0.85) : c)
        : (t.darkMode
              ? c.withOpacity(_hovered ? 0.22 : 0.12)
              : c.withOpacity(_hovered ? 0.16 : 0.08));

    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(9),
            border: widget.filled
                ? null
                : Border.all(color: c.withOpacity(0.3)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.icon,
                size: 14,
                color: widget.filled ? Colors.white : c,
              ),
              const SizedBox(width: 6),
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.filled ? Colors.white : c,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  EMPTY STATE
// ─────────────────────────────────────────────────────────────────────────────
class _EmptyState extends StatelessWidget {
  final int tab;
  final bool hasSearch;
  const _EmptyState({required this.tab, required this.hasSearch});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _t.surfaceAlt,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                hasSearch
                    ? Icons.search_off_rounded
                    : (tab == 0
                          ? Icons.inbox_rounded
                          : Icons.people_outline_rounded),
                color: _t.sub,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              hasSearch
                  ? 'No results found'
                  : (tab == 0 ? 'No pending requests' : 'No members yet'),
              style: TextStyle(
                color: _t.text,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              hasSearch
                  ? 'Try a different keyword'
                  : (tab == 0
                        ? "You're all caught up — nothing to review"
                        : 'Approved practitioners will appear here'),
              style: TextStyle(color: _t.sub, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  DELETE CONFIRMATION DIALOG
// ─────────────────────────────────────────────────────────────────────────────
class _DeleteDialog extends StatelessWidget {
  final String name;
  const _DeleteDialog({required this.name});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AdminTheme.instance,
      builder: (_, __) => Dialog(
        backgroundColor: _t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Container(
          width: 400,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AdminTheme.red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: AdminTheme.red.withOpacity(0.2)),
                ),
                child: const Icon(
                  Icons.person_remove_rounded,
                  color: AdminTheme.red,
                  size: 22,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Remove Account',
                style: TextStyle(
                  color: _t.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "You are about to permanently remove $name's account. "
                "All associated data will be lost and this cannot be undone.",
                style: TextStyle(color: _t.sub, fontSize: 13, height: 1.6),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: _t.border),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(
                        'Cancel',
                        style: TextStyle(
                          color: _t.sub,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AdminTheme.red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Delete Account',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
