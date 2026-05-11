import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/complaint.dart';
import 'package:admin_app/district.dart';
import 'package:admin_app/feedback.dart';
import 'package:admin_app/place.dart';
import 'package:admin_app/login.dart';
import 'package:admin_app/psychologistlist.dart';
import 'package:admin_app/parentlist.dart';
import 'package:admin_app/theme_provider.dart';

// ─── Supabase client ──────────────────────────────────────────────────────────
final _supabase = Supabase.instance.client;

// ─── Palette ──────────────────────────────────────────────────────────────────
const _accent = AdminTheme.accent;
const _green = AdminTheme.green;
const _red = AdminTheme.red;
const _amber = AdminTheme.amber;
const _blue = AdminTheme.blue;
const _textWhite = AdminTheme.textWhite;
const _textDark = AdminTheme.textDark;

const _monthNames = [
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

const _avatarPalette = [
  _accent,
  _green,
  _amber,
  _red,
  _blue,
  Color(0xFFE879F9),
  Color(0xFF34D399),
  Color(0xFFFBBF24),
];
Color _avatarColor(int i) => _avatarPalette[i % _avatarPalette.length];
String _initials(String? name) {
  if (name == null || name.trim().isEmpty) return '?';
  final p = name.trim().split(RegExp(r'\s+'));
  return p.length >= 2
      ? '${p[0][0]}${p[1][0]}'.toUpperCase()
      : p[0][0].toUpperCase();
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inSeconds < 60) return 'just now';
  if (d.inMinutes < 60) return '${d.inMinutes}m ago';
  if (d.inHours < 24) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

// ─── Sentiment keyword lists ──────────────────────────────────────────────────
const _positiveWords = [
  'good',
  'great',
  'excellent',
  'amazing',
  'wonderful',
  'fantastic',
  'helpful',
  'nice',
  'best',
  'love',
  'happy',
  'satisfied',
  'perfect',
  'awesome',
  'brilliant',
  'outstanding',
  'superb',
  'recommend',
  'thank',
  'positive',
  'impressed',
  'professional',
  'caring',
  'supportive',
  'kind',
  'effective',
  'progress',
  'improved',
  'better',
  'comfortable',
  'confident',
  'pleased',
  'enjoy',
  'enjoyed',
  'appreciate',
  'appreciated',
  'useful',
  'clear',
  'friendly',
  'responsive',
  'reliable',
  'smooth',
  'easy',
  'quick',
  'fast',
];
const _negativeWords = [
  'bad',
  'poor',
  'terrible',
  'awful',
  'horrible',
  'worst',
  'hate',
  'unhappy',
  'unsatisfied',
  'disappointed',
  'rude',
  'useless',
  'waste',
  'problem',
  'issue',
  'complaint',
  'wrong',
  'failed',
  'negative',
  'slow',
  'late',
  'unprofessional',
  'uncomfortable',
  'worried',
  'frustrated',
  'angry',
  'difficult',
  'not good',
  'no help',
  'no response',
  'boring',
  'confusing',
  'confused',
  'broken',
  'crash',
  'bug',
  'error',
  'missing',
  'lacking',
  'never',
  'cannot',
  'can\'t',
  'hard to',
  'not working',
  'doesn\'t work',
];

/// Returns 1 (positive), -1 (negative) or 0 (neutral).
int _sentimentScore(String? text) {
  if (text == null || text.trim().isEmpty) return 0;
  final lower = text.toLowerCase();
  int score = 0;
  for (final w in _positiveWords) {
    if (lower.contains(w)) score++;
  }
  for (final w in _negativeWords) {
    if (lower.contains(w)) score--;
  }
  if (score > 0) return 1;
  if (score < 0) return -1;
  return 0;
}

/// Picks the first non-null, non-empty string from a map row,
/// trying all known column names for feedback text.
String _extractFeedbackText(Map<String, dynamic> row) {
  const candidates = [
    'feedback_content',
    'feedback_message',
    'feedback_comment',
    'feedback_text',
    'feedback_description',
    'feedback_detail',
    'feedback_body',
    'message',
    'content',
    'comment',
    'description',
    'text',
    'body',
    'review',
    'feedback_review',
    'note',
    'notes',
  ];
  for (final key in candidates) {
    final val = row[key];
    if (val is String && val.trim().isNotEmpty) return val.trim();
  }
  // Last resort: scan ALL string values in the row
  for (final entry in row.entries) {
    final val = entry.value;
    if (val is String &&
        val.trim().isNotEmpty &&
        !entry.key.contains('_id') &&
        !entry.key.contains('created') &&
        !entry.key.contains('updated')) {
      return val.trim();
    }
  }
  return '';
}

// ─── Models ───────────────────────────────────────────────────────────────────
class _AppNotification {
  final String id, title, body;
  final Color color;
  final IconData icon;
  final DateTime time;
  bool read;
  _AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.color,
    required this.icon,
    required this.time,
    this.read = false,
  });
}

class _DashStats {
  final int psychologists, parents, children, feedbacks;
  const _DashStats({
    required this.psychologists,
    required this.parents,
    required this.children,
    required this.feedbacks,
  });
}

class _WeekPoint {
  final String day;
  final int parents, psychologists;
  const _WeekPoint(this.day, this.parents, this.psychologists);
}

class _PsyApptRow {
  final String name, initials;
  final int appointments;
  final Color color;
  const _PsyApptRow({
    required this.name,
    required this.initials,
    required this.appointments,
    required this.color,
  });
}

class _PsyRow {
  final String name, qualification, status, initials;
  final int sessions;
  final Color color;
  const _PsyRow({
    required this.name,
    required this.qualification,
    required this.status,
    required this.sessions,
    required this.initials,
    required this.color,
  });
}

class _ParentRow {
  final String name, childName, joined, status, initials;
  final Color color;
  const _ParentRow({
    required this.name,
    required this.childName,
    required this.joined,
    required this.status,
    required this.initials,
    required this.color,
  });
}

class _UpcomingAppt {
  final String id, parentName, psychologistName, date, time, initials;
  final Color color;
  const _UpcomingAppt({
    required this.id,
    required this.parentName,
    required this.psychologistName,
    required this.date,
    required this.time,
    required this.initials,
    required this.color,
  });
}

class _ComplaintItem {
  final String title, content, submittedBy, date;
  final bool hasReply;
  const _ComplaintItem({
    required this.title,
    required this.content,
    required this.submittedBy,
    required this.date,
    required this.hasReply,
  });
}

class _ActivityItem {
  final String title, subtitle;
  final IconData icon;
  final Color color;
  final DateTime time;
  const _ActivityItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.time,
  });
}

class _NavItem {
  final IconData icon;
  final String label;
  const _NavItem(this.icon, this.label);
}

// ─── Dashboard ────────────────────────────────────────────────────────────────
class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard>
    with SingleTickerProviderStateMixin, AdminThemeMixin {
  int _selectedNav = 0;
  bool _loading = true;
  bool _showNotifPanel = false;
  String? _error;

  // Admin
  String _adminName = 'Admin';
  String _adminEmail = '';
  final GlobalKey _adminCardKey = GlobalKey();

  // Data
  final List<_AppNotification> _notifications = [];
  _DashStats _stats = const _DashStats(
    psychologists: 0,
    parents: 0,
    children: 0,
    feedbacks: 0,
  );
  List<_WeekPoint> _weekData = [];
  List<_PsyApptRow> _psyApptData = [];
  List<_PsyRow> _recentPsy = [];
  List<_ParentRow> _recentPar = [];
  List<_ComplaintItem> _complaints = [];
  List<_ActivityItem> _recentActivity = [];

  // Feedback sentiment
  int _positiveFeedbacks = 0;
  int _negativeFeedbacks = 0;
  int _neutralFeedbacks = 0;
  int _totalFeedbacks = 0;
  // Column name we found that actually holds text
  String _feedbackTextColumn = '';

  OverlayEntry? _toastEntry;

  static const _navItems = [
    _NavItem(Icons.dashboard_rounded, 'Overview'),
    _NavItem(Icons.psychology_rounded, 'Psychologists'),
    _NavItem(Icons.people_alt_rounded, 'Parents'),
    _NavItem(Icons.location_city_rounded, 'Districts'),
    _NavItem(Icons.place_rounded, 'Places'),
    _NavItem(Icons.feedback_rounded, 'Feedback'),
    _NavItem(Icons.report_problem_rounded, 'Complaints'),
  ];

  AdminTheme get t => AdminTheme.instance;
  bool get _dark => t.darkMode;
  int get _unread => _notifications.where((n) => !n.read).length;

  @override
  void initState() {
    super.initState();
    _loadAdminInfo();
    _loadAll();
  }

  // ── Admin info ─────────────────────────────────────────────────────────────
  Future<void> _loadAdminInfo() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    if (mounted) setState(() => _adminEmail = user.email ?? '');
    try {
      final byId = await _supabase
          .from('tbl_admin')
          .select('admin_name')
          .eq('admin_id', user.id)
          .maybeSingle();
      if (byId != null && mounted) {
        setState(() => _adminName = byId['admin_name'] ?? 'Admin');
        return;
      }
      final byEmail = await _supabase
          .from('tbl_admin')
          .select('admin_name')
          .eq('admin_email', user.email ?? '')
          .maybeSingle();
      if (byEmail != null && mounted) {
        setState(() => _adminName = byEmail['admin_name'] ?? 'Admin');
        return;
      }
      if (mounted && (user.email ?? '').isNotEmpty) {
        setState(
          () => _adminName = user.email!
              .split('@')
              .first
              .split(RegExp(r'[._]'))
              .map(
                (w) =>
                    w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}',
              )
              .join(' '),
        );
      }
    } catch (e) {
      debugPrint('_loadAdminInfo: $e');
      if (mounted && _adminEmail.isNotEmpty)
        setState(() => _adminName = _adminEmail.split('@').first);
    }
  }

  // ── Load all ───────────────────────────────────────────────────────────────
  Future<void> _loadAll() async {
    if (mounted)
      setState(() {
        _loading = true;
        _error = null;
      });
    try {
      await Future.wait([
        _loadStats(),
        _loadWeeklyActivity(),
        _loadPsyAppointments(),
        _loadRecentPsy(),
        _loadRecentParents(),

        _loadFeedbackSentiment(),
        _loadRecentActivity(),
      ]);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  // ── Stats ──────────────────────────────────────────────────────────────────
  Future<void> _loadStats() async {
    final r = await Future.wait([
      _supabase
          .from('tbl_psychologist')
          .select('psychologist_id')
          .count(CountOption.exact),
      _supabase.from('tbl_parent').select('parent_id').count(CountOption.exact),
      _supabase.from('tbl_child').select('child_id').count(CountOption.exact),
      _supabase
          .from('tbl_feedback')
          .select('feedback_id')
          .count(CountOption.exact),
    ]);
    if (!mounted) return;
    setState(
      () => _stats = _DashStats(
        psychologists: r[0].count ?? 0,
        parents: r[1].count ?? 0,
        children: r[2].count ?? 0,
        feedbacks: r[3].count ?? 0,
      ),
    );
  }

  // ── Weekly activity ────────────────────────────────────────────────────────
  Future<void> _loadWeeklyActivity() async {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekStart = DateTime(monday.year, monday.month, monday.day);
    final weekEnd = weekStart.add(const Duration(days: 7));
    final s = weekStart.toIso8601String().substring(0, 10);
    final e = weekEnd.toIso8601String().substring(0, 10);
    final apptData = await _supabase
        .from('tbl_appointment')
        .select('appointment_date')
        .gte('appointment_date', s)
        .lt('appointment_date', e);
    final availData = await _supabase
        .from('tbl_availability')
        .select('created_at')
        .gte('created_at', s)
        .lt('created_at', e);
    final parDow = List<int>.filled(7, 0);
    final psyDow = List<int>.filled(7, 0);
    for (final row in apptData as List) {
      final d = DateTime.tryParse(row['appointment_date'] ?? '');
      if (d != null) {
        final i = d.weekday - 1;
        if (i < 7) parDow[i]++;
      }
    }
    for (final row in availData as List) {
      final d = DateTime.tryParse(row['created_at'] ?? '');
      if (d != null) {
        final i = d.weekday - 1;
        if (i < 7) psyDow[i]++;
      }
    }
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    if (!mounted) return;
    setState(
      () => _weekData = List.generate(
        7,
        (i) => _WeekPoint(days[i], parDow[i], psyDow[i]),
      ),
    );
  }

  // ── Appointments per psy ───────────────────────────────────────────────────
  Future<void> _loadPsyAppointments() async {
    final psyData = await _supabase
        .from('tbl_psychologist')
        .select('psychologist_id, psychologist_name')
        .order('psychologist_name');
    final apptData = await _supabase
        .from('tbl_appointment')
        .select('psychologist_id');
    final countMap = <String, int>{};
    for (final row in apptData as List) {
      final id = row['psychologist_id'] as String?;
      if (id != null) countMap[id] = (countMap[id] ?? 0) + 1;
    }
    final rows = <_PsyApptRow>[];
    for (int i = 0; i < (psyData as List).length; i++) {
      final p = psyData[i];
      rows.add(
        _PsyApptRow(
          name: p['psychologist_name'] ?? 'Unknown',
          initials: _initials(p['psychologist_name']),
          appointments: countMap[p['psychologist_id'] as String] ?? 0,
          color: _avatarColor(i),
        ),
      );
    }
    rows.sort((a, b) => b.appointments.compareTo(a.appointments));
    if (!mounted) return;
    setState(() => _psyApptData = rows.take(8).toList());
  }

  // ── Recent psychologists ───────────────────────────────────────────────────
  Future<void> _loadRecentPsy() async {
    final data = await _supabase
        .from('tbl_psychologist')
        .select(
          'psychologist_id, psychologist_name, psychologist_qualification, psychologist_status',
        )
        .order('created_at', ascending: false)
        .limit(4);
    final rows = <_PsyRow>[];
    for (int i = 0; i < (data as List).length; i++) {
      final p = data[i];
      final ar = await _supabase
          .from('tbl_appointment')
          .select('appointment_id')
          .eq('psychologist_id', p['psychologist_id'] as String)
          .count(CountOption.exact);
      rows.add(
        _PsyRow(
          name: p['psychologist_name'] ?? 'Unknown',
          qualification: p['psychologist_qualification'] ?? 'N/A',
          status: ((p['psychologist_status'] as num?)?.toInt() ?? 0) == 1
              ? 'Active'
              : 'Inactive',
          sessions: ar.count ?? 0,
          initials: _initials(p['psychologist_name']),
          color: _avatarColor(i),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _recentPsy = rows);
  }

  // ── Recent parents ─────────────────────────────────────────────────────────
  Future<void> _loadRecentParents() async {
    final data = await _supabase
        .from('tbl_parent')
        .select('parent_id, parent_name, parent_status, created_at')
        .order('created_at', ascending: false)
        .limit(4);
    final rows = <_ParentRow>[];
    for (int i = 0; i < (data as List).length; i++) {
      final p = data[i];
      final childD = await _supabase
          .from('tbl_child')
          .select('child_name')
          .eq('parent_id', p['parent_id'] as String)
          .limit(1);
      final child = (childD as List).isNotEmpty
          ? (childD[0]['child_name'] ?? 'No child')
          : 'No child';
      final d = DateTime.tryParse(p['created_at'] ?? '');
      rows.add(
        _ParentRow(
          name: p['parent_name'] ?? 'Unknown',
          childName: child,
          joined: d != null ? '${_monthNames[d.month - 1]} ${d.day}' : '',
          status: ((p['parent_status'] as num?)?.toInt() ?? 0) == 1
              ? 'Active'
              : 'Inactive',
          initials: _initials(p['parent_name']),
          color: _avatarColor(i),
        ),
      );
    }
    if (!mounted) return;
    setState(() => _recentPar = rows);
  }

  // ── Feedback sentiment — fetches ALL columns (*) so no column-name guessing ─
  //
  // Strategy:
  //   1. SELECT * FROM tbl_feedback  (gets every column)
  //   2. For each row call _extractFeedbackText() which scans ALL string
  //      fields and picks the first meaningful one.
  //   3. Run sentiment on that text.
  //
  // This works regardless of what the text column is named in your DB.
  Future<void> _loadFeedbackSentiment() async {
    try {
      // Fetch ALL columns — this never fails due to a wrong column name
      final data = await _supabase.from('tbl_feedback').select('*');

      int pos = 0, neg = 0, neu = 0;
      String foundColumn = '';

      for (final row in data as List) {
        final text = _extractFeedbackText(row);

        // Record the first column name we used so we can show it in debug
        if (foundColumn.isEmpty && text.isNotEmpty) {
          for (final entry in row.entries) {
            if (entry.value == text) {
              foundColumn = entry.key;
              break;
            }
          }
        }

        final score = _sentimentScore(text);
        if (score > 0)
          pos++;
        else if (score < 0)
          neg++;
        else
          neu++;
      }

      debugPrint(
        'Feedback sentiment: using column "$foundColumn", '
        'pos=$pos neu=$neu neg=$neg total=${data.length}',
      );

      if (!mounted) return;
      setState(() {
        _positiveFeedbacks = pos;
        _negativeFeedbacks = neg;
        _neutralFeedbacks = neu;
        _totalFeedbacks = data.length;
        _feedbackTextColumn = foundColumn;
      });
    } catch (e) {
      debugPrint('_loadFeedbackSentiment error: $e');
    }
  }

  // ── Recent activity — real data, latest first ──────────────────────────────
  Future<void> _loadRecentActivity() async {
    final items = <_ActivityItem>[];
    try {
      // 1. Recent parent registrations
      final parents = await _supabase
          .from('tbl_parent')
          .select('parent_name, created_at')
          .order('created_at', ascending: false)
          .limit(3);
      for (final p in parents as List) {
        final d = DateTime.tryParse(p['created_at'] ?? '');
        if (d != null)
          items.add(
            _ActivityItem(
              title: 'New parent registered',
              subtitle: p['parent_name'] ?? 'Unknown',
              icon: Icons.person_add_rounded,
              color: _green,
              time: d,
            ),
          );
      }

      // 2. Recent psychologist registrations
      final psys = await _supabase
          .from('tbl_psychologist')
          .select('psychologist_name, created_at')
          .order('created_at', ascending: false)
          .limit(2);
      for (final p in psys as List) {
        final d = DateTime.tryParse(p['created_at'] ?? '');
        if (d != null)
          items.add(
            _ActivityItem(
              title: 'New psychologist joined',
              subtitle: p['psychologist_name'] ?? 'Unknown',
              icon: Icons.psychology_rounded,
              color: _accent,
              time: d,
            ),
          );
      }

      // 3. Recent appointments
      final appts = await _supabase
          .from('tbl_appointment')
          .select('booking_date, created_at, parent_id')
          .order('created_at', ascending: false)
          .limit(3);
      for (final a in appts as List) {
        final d = DateTime.tryParse(a['created_at'] ?? '');
        if (d != null) {
          String pName = '';
          try {
            final pd = await _supabase
                .from('tbl_parent')
                .select('parent_name')
                .eq('parent_id', a['parent_id'] ?? '')
                .maybeSingle();
            if (pd != null) pName = pd['parent_name'] ?? '';
          } catch (_) {}
          items.add(
            _ActivityItem(
              title: 'Appointment booked',
              subtitle: pName.isNotEmpty
                  ? '$pName · ${a['booking_date'] ?? ''}'
                  : a['booking_date'] ?? '',
              icon: Icons.event_rounded,
              color: _blue,
              time: d,
            ),
          );
        }
      }

      // 4. Recent feedbacks
      final feedbacks = await _supabase
          .from('tbl_feedback')
          .select('created_at, parent_id')
          .order('created_at', ascending: false)
          .limit(2);
      for (final f in feedbacks as List) {
        final d = DateTime.tryParse(f['created_at'] ?? '');
        if (d != null) {
          String pName = '';
          try {
            final pd = await _supabase
                .from('tbl_parent')
                .select('parent_name')
                .eq('parent_id', f['parent_id'] ?? '')
                .maybeSingle();
            if (pd != null) pName = pd['parent_name'] ?? '';
          } catch (_) {}
          items.add(
            _ActivityItem(
              title: 'Feedback submitted',
              subtitle: pName.isNotEmpty ? pName : 'By a parent',
              icon: Icons.feedback_rounded,
              color: _amber,
              time: d,
            ),
          );
        }
      }

      // 5. Recent complaints
      final complaints = await _supabase
          .from('tbl_complaint')
          .select('complaint_title, created_at')
          .order('created_at', ascending: false)
          .limit(2);
      for (final c in complaints as List) {
        final d = DateTime.tryParse(c['created_at'] ?? '');
        if (d != null)
          items.add(
            _ActivityItem(
              title: 'Complaint filed',
              subtitle: c['complaint_title'] ?? 'No title',
              icon: Icons.report_problem_rounded,
              color: _red,
              time: d,
            ),
          );
      }

      // Sort latest first
      items.sort((a, b) => b.time.compareTo(a.time));
    } catch (e) {
      debugPrint('_loadRecentActivity: $e');
    }
    if (!mounted) return;
    setState(() => _recentActivity = items.take(8).toList());
  }

  // ── Notifications ──────────────────────────────────────────────────────────
  void _pushNotification(_AppNotification n) {
    if (!mounted) return;
    setState(() => _notifications.insert(0, n));
    _showToast(n);
  }

  void _showToast(_AppNotification n) {
    _toastEntry?.remove();
    _toastEntry = OverlayEntry(
      builder: (_) => _ToastBanner(
        notification: n,
        darkMode: _dark,
        onDismiss: () {
          _toastEntry?.remove();
          _toastEntry = null;
        },
      ),
    );
    Overlay.of(context).insert(_toastEntry!);
    Future.delayed(const Duration(seconds: 5), () {
      _toastEntry?.remove();
      _toastEntry = null;
    });
  }

  // ── Logout ─────────────────────────────────────────────────────────────────
  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (ctx) => Dialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: 340,
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: _red.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.logout_rounded, color: _red, size: 28),
              ),
              const SizedBox(height: 18),
              Text(
                'Sign Out',
                style: TextStyle(
                  color: t.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Are you sure you want to sign out\nof Little Steps Admin?',
                style: TextStyle(color: t.sub, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 26),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: t.border),
                        foregroundColor: t.sub,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _red,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'Sign Out',
                        style: TextStyle(fontWeight: FontWeight.w600),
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
    if (confirmed == true && mounted) {
      try {
        await _supabase.auth.signOut();
        // Change this in your _logout function:
        if (mounted) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (context) => const Login()),
            (route) => false, // This clears the entire navigation stack
          );
        }
      } catch (e) {
        print('Logout error: $e');

        if (mounted)
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Sign out failed: $e'),
              backgroundColor: _red,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          );
      }
    }
  }

  // ── Admin menu ─────────────────────────────────────────────────────────────
  void _openAdminMenu() async {
    final box = _adminCardKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final offset = box.localToGlobal(Offset.zero);
    final size = box.size;
    final result = await showMenu<String>(
      context: context,
      color: t.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(color: t.border),
      ),
      elevation: 12,
      position: RelativeRect.fromLTRB(
        offset.dx,
        offset.dy - 105,
        offset.dx + size.width,
        offset.dy,
      ),
      items: [
        PopupMenuItem<String>(
          value: 'logout',
          padding: EdgeInsets.zero,
          child: _MenuTile(
            icon: Icons.logout_rounded,
            label: 'Sign Out',
            color: _red,
            text: t.text,
            onTap: () => Navigator.pop(context, 'logout'),
          ),
        ),
      ],
    );
    if (!mounted) return;
    if (result == 'logout') _logout();
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: t.bg,
    body: Stack(
      children: [
        Row(
          children: [
            _buildSidebar(),
            Expanded(child: _buildContent()),
          ],
        ),
        if (_showNotifPanel) _buildNotifPanel(),
      ],
    ),
  );

  Widget _buildContent() {
    switch (_selectedNav) {
      case 1:
        return const Psychologistlist();
      case 2:
        return const Parentlist();
      case 3:
        return const District();
      case 4:
        return const Place();
      case 5:
        return const FeedbackPage();
      case 6:
        return const Complaint();
      default:
        return _buildMain();
    }
  }

  // ── SIDEBAR ────────────────────────────────────────────────────────────────
  Widget _buildSidebar() => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    width: 210,
    decoration: BoxDecoration(
      color: t.sidebarBg,
      border: Border(right: BorderSide(color: t.sidebarBrd, width: 1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Logo
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 28),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_accent, _red],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x557C6FFF),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: const Center(
                  child: Text('⚡', style: TextStyle(fontSize: 16)),
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Little Steps',
                    style: TextStyle(
                      color: t.userName,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                  Text(
                    'ADMIN CONSOLE',
                    style: TextStyle(
                      color: t.navInact,
                      fontSize: 8.5,
                      letterSpacing: 1.2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        // Nav items
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: _navItems.length,
            itemBuilder: (_, i) {
              final active = i == _selectedNav;
              return GestureDetector(
                onTap: () => setState(() {
                  _selectedNav = i;
                  _showNotifPanel = false;
                }),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.only(bottom: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: active
                        ? _accent.withOpacity(0.13)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: active
                          ? _accent.withOpacity(0.3)
                          : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _navItems[i].icon,
                        size: 17,
                        color: active ? _accent : t.navInact,
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Text(
                          _navItems[i].label,
                          style: TextStyle(
                            color: active ? _accent : t.navInact,
                            fontSize: 13,
                            fontWeight: active
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (active)
                        Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: _accent,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        // Admin card at sidebar bottom
        Padding(
          padding: const EdgeInsets.all(14),
          child: AnimatedContainer(
            key: _adminCardKey,
            duration: const Duration(milliseconds: 300),
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: t.userCard,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [_accent, _red]),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      _initials(_adminName),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _adminName,
                        style: TextStyle(
                          color: t.userName,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                      Text(
                        _adminEmail.isNotEmpty ? _adminEmail : 'Super Admin',
                        style: TextStyle(color: t.navInact, fontSize: 9.5),
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: _openAdminMenu,
                  child: Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      color: Colors.transparent,
                    ),
                    child: Icon(
                      Icons.more_vert_rounded,
                      color: t.navInact,
                      size: 16,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  // ── MAIN ───────────────────────────────────────────────────────────────────
  Widget _buildMain() => Column(
    children: [
      _buildTopBar(),
      Expanded(
        child: _loading
            ? Center(child: CircularProgressIndicator(color: _accent))
            : _error != null
            ? _buildErrorView()
            : _buildBody(),
      ),
    ],
  );

  Widget _buildErrorView() => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded, color: _red, size: 52),
          const SizedBox(height: 14),
          Text(
            'Failed to load data',
            style: TextStyle(
              color: t.text,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error!,
            style: TextStyle(color: t.sub, fontSize: 12),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: _loadAll,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
            style: ElevatedButton.styleFrom(
              backgroundColor: _accent,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    ),
  );

  // ── BODY ───────────────────────────────────────────────────────────────────
  Widget _buildBody() => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(26, 22, 26, 36),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Page title + refresh
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Dashboard Overview',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Live data · Supabase',
                    style: TextStyle(color: t.sub, fontSize: 12),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: _loadAll,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _accent.withOpacity(0.3), width: 1),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.refresh_rounded, color: _accent, size: 15),
                    SizedBox(width: 6),
                    Text(
                      'Refresh',
                      style: TextStyle(
                        color: _accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),

        _buildStatCards(),
        const SizedBox(height: 20),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: _buildPsyAppointmentsChart()),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: _buildWeeklyActivityChart()),
          ],
        ),
        const SizedBox(height: 18),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(width: 16),
            Expanded(flex: 2, child: _buildComplaintSummary()),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: _buildFeedbackSentimentCard()),
          ],
        ),
        const SizedBox(height: 18),

        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildRecentPsyWidget()),
            const SizedBox(width: 16),
            Expanded(child: _buildRecentParentsWidget()),
            const SizedBox(width: 16),
            Expanded(child: _buildRecentActivityWidget()),
          ],
        ),
      ],
    ),
  );

  // ── TOP BAR ────────────────────────────────────────────────────────────────
  Widget _buildTopBar() => Container(
    height: 60,
    padding: const EdgeInsets.symmetric(horizontal: 26),
    decoration: BoxDecoration(
      color: t.surface,
      border: Border(bottom: BorderSide(color: t.border, width: 1)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: t.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: t.border, width: 1),
            ),
          ),
        ),
        const SizedBox(width: 16),
        GestureDetector(
          onTap: () => setState(() {
            _showNotifPanel = !_showNotifPanel;
            if (_showNotifPanel) for (final n in _notifications) n.read = true;
          }),
          child: Stack(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: _showNotifPanel
                      ? _accent.withOpacity(0.15)
                      : t.surfaceAlt,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _showNotifPanel
                        ? _accent.withOpacity(0.4)
                        : t.border,
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.notifications_rounded,
                  color: _showNotifPanel ? _accent : t.sub,
                  size: 18,
                ),
              ),
              if (_unread > 0)
                Positioned(
                  right: 4,
                  top: 4,
                  child: Container(
                    width: 16,
                    height: 16,
                    decoration: BoxDecoration(
                      color: _red,
                      shape: BoxShape.circle,
                      border: Border.all(color: t.surface, width: 1.5),
                    ),
                    child: Center(
                      child: Text(
                        '$_unread',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 8.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: t.surfaceAlt,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.border, width: 1),
          ),
          child: Icon(Icons.help_outline_rounded, color: t.sub, size: 18),
        ),
        const SizedBox(width: 12),
        GestureDetector(
          onTap: () => t.toggle(),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: _dark ? const Color(0xFF1E2535) : const Color(0xFFE2E8F0),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.border, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  width: 32,
                  height: 18,
                  decoration: BoxDecoration(
                    color: _dark ? _accent : const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 250),
                        left: _dark ? 17 : 3,
                        top: 3,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _dark ? '🌙  Dark' : '☀️  Light',
                  style: TextStyle(
                    color: t.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),

        // Profile chip
      ],
    ),
  );

  // ── NOTIFICATION PANEL ─────────────────────────────────────────────────────
  Widget _buildNotifPanel() => Positioned(
    top: 0,
    right: 0,
    bottom: 0,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 340,
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(left: BorderSide(color: t.border, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(_dark ? 0.4 : 0.12),
            blurRadius: 24,
            offset: const Offset(-4, 0),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 16, 16),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: t.border, width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Notifications',
                        style: TextStyle(
                          color: t.text,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_notifications.length} total · $_unread unread',
                        style: TextStyle(color: t.sub, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                if (_notifications.isNotEmpty)
                  GestureDetector(
                    onTap: () => setState(() => _notifications.clear()),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _red.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: _red.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: const Text(
                        'Clear all',
                        style: TextStyle(
                          color: _red,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => setState(() => _showNotifPanel = false),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: t.surfaceAlt,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: t.border),
                    ),
                    child: Icon(Icons.close_rounded, color: t.sub, size: 16),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _notifications.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          color: t.sub,
                          size: 44,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'No notifications yet',
                          style: TextStyle(color: t.sub, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Sign-up alerts will appear here',
                          style: TextStyle(
                            color: t.sub.withOpacity(0.6),
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _notifications.length,
                    separatorBuilder: (_, __) =>
                        Divider(color: t.border, height: 1),
                    itemBuilder: (_, i) => _NotifTile(
                      n: _notifications[i],
                      text: t.text,
                      sub: t.sub,
                      surfaceAlt: t.surfaceAlt,
                      border: t.border,
                    ),
                  ),
          ),
        ],
      ),
    ),
  );

  // ══════════════════════════════════════════════════════════════════════════
  //  SECTION WIDGETS
  // ══════════════════════════════════════════════════════════════════════════

  Widget _buildStatCards() {
    final cards = [
      (
        title: 'Psychologists',
        value: _stats.psychologists,
        emoji: '🧠',
        color: _accent,
        max: 200,
      ),
      (
        title: 'Parents',
        value: _stats.parents,
        emoji: '👨‍👩‍👧',
        color: _green,
        max: 1000,
      ),
      (
        title: 'Children',
        value: _stats.children,
        emoji: '🧒',
        color: _amber,
        max: 1000,
      ),
      (
        title: 'Feedbacks',
        value: _stats.feedbacks,
        emoji: '💬',
        color: _red,
        max: 500,
      ),
    ];
    return Row(
      children: cards.asMap().entries.map((e) {
        final c = e.value;
        final last = e.key == cards.length - 1;
        final prog = (c.value / c.max).clamp(0.0, 1.0);
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: last ? 0 : 14),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: t.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        c.title,
                        style: TextStyle(
                          color: t.sub,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: c.color.withOpacity(0.13),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text(
                            c.emoji,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    '${c.value}',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(
                      value: prog,
                      backgroundColor: t.surfaceAlt,
                      valueColor: AlwaysStoppedAnimation(c.color),
                      minHeight: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPsyAppointmentsChart() {
    if (_psyApptData.isEmpty)
      return _emptyCard('Appointments per Psychologist', 'No appointment data');
    final maxVal = _psyApptData
        .map((r) => r.appointments)
        .reduce((a, b) => a > b ? a : b)
        .toDouble();
    final safeMax = maxVal == 0 ? 1.0 : maxVal;
    const barH = 140.0;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Appointments per Psychologist',
                    style: TextStyle(
                      color: t.text,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Top ${_psyApptData.length} by total appointments',
                    style: TextStyle(color: t.sub, fontSize: 11),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _blue.withOpacity(0.3), width: 1),
                ),
                child: Text(
                  '${_psyApptData.fold(0, (s, r) => s + r.appointments)} Total',
                  style: const TextStyle(
                    color: _blue,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: barH + 72,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _psyApptData.map((row) {
                final bh = (row.appointments / safeMax) * barH;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Text(
                          '${row.appointments}',
                          style: TextStyle(
                            color: row.color,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 800),
                          curve: Curves.easeOutCubic,
                          height: bh < 4 ? 4 : bh,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [row.color, row.color.withOpacity(0.5)],
                            ),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: row.color.withOpacity(0.25),
                                blurRadius: 6,
                                offset: const Offset(0, -2),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                            color: row.color.withOpacity(0.15),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: row.color.withOpacity(0.4),
                              width: 1.5,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              row.initials,
                              style: TextStyle(
                                color: row.color,
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          row.name.split(' ').first,
                          style: TextStyle(color: t.sub, fontSize: 9.5),
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyActivityChart() {
    if (_weekData.isEmpty)
      return _emptyCard('This Week\'s Activity', 'No data available');
    final maxVal = _weekData
        .map(
          (d) => [d.parents, d.psychologists].reduce((a, b) => a > b ? a : b),
        )
        .reduce((a, b) => a > b ? a : b)
        .toDouble();
    final safeMax = maxVal == 0 ? 1.0 : maxVal;
    const barH = 130.0;
    final todayIdx = DateTime.now().weekday - 1;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This Week\'s Activity',
            style: TextStyle(
              color: t.text,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Parent bookings & psychologist slots',
            style: TextStyle(color: t.sub, fontSize: 11),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _Legend(color: _green, label: 'Parents', sub: t.sub),
              const SizedBox(width: 12),
              _Legend(color: _accent, label: 'Psychologists', sub: t.sub),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: barH + 40,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _weekData.asMap().entries.map((e) {
                final i = e.key;
                final d = e.value;
                final isToday = i == todayIdx;
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 700),
                                height: (d.parents / safeMax) * barH,
                                constraints: const BoxConstraints(minHeight: 4),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: isToday
                                        ? [_green, _green.withOpacity(0.6)]
                                        : [
                                            _green.withOpacity(0.7),
                                            _green.withOpacity(0.3),
                                          ],
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                  boxShadow: isToday
                                      ? [
                                          BoxShadow(
                                            color: _green.withOpacity(0.4),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 700),
                                height: (d.psychologists / safeMax) * barH,
                                constraints: const BoxConstraints(minHeight: 4),
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.bottomCenter,
                                    end: Alignment.topCenter,
                                    colors: isToday
                                        ? [_accent, _accent.withOpacity(0.6)]
                                        : [
                                            _accent.withOpacity(0.7),
                                            _accent.withOpacity(0.3),
                                          ],
                                  ),
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                  boxShadow: isToday
                                      ? [
                                          BoxShadow(
                                            color: _accent.withOpacity(0.4),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          d.day,
                          style: TextStyle(
                            color: isToday ? _accent : t.sub,
                            fontSize: 10.5,
                            fontWeight: isToday
                                ? FontWeight.w700
                                : FontWeight.normal,
                          ),
                        ),
                        if (isToday)
                          Container(
                            width: 4,
                            height: 4,
                            margin: const EdgeInsets.only(top: 2),
                            decoration: const BoxDecoration(
                              color: _accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComplaintSummary() {
    final replied = _complaints.where((c) => c.hasReply).length;
    final unanswered = _complaints.where((c) => !c.hasReply).length;
    final total = _complaints.length;
    return Container(
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border, width: 1),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: _red.withOpacity(0.13),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.report_problem_rounded,
                        color: _red,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Complaint Summary',
                      style: TextStyle(
                        color: t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => setState(() => _selectedNav = 6),
                  child: _ViewAllBtn(color: _red),
                ),
              ],
            ),
          ),
          Divider(color: t.border, height: 1),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                _StatPill(label: 'Total', value: total, color: _blue),
                const SizedBox(width: 8),
                _StatPill(label: 'Replied', value: replied, color: _green),
                const SizedBox(width: 8),
                _StatPill(
                  label: 'Awaiting Reply',
                  value: unanswered,
                  color: _amber,
                ),
              ],
            ),
          ),
          if (_complaints.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: _emptyStateRow(
                'No complaints found',
                Icons.check_circle_outline_rounded,
                _green,
              ),
            )
          else
            ..._complaints.take(3).toList().asMap().entries.map((e) {
              final c = e.value;
              final last =
                  e.key ==
                  (_complaints.length < 3 ? _complaints.length - 1 : 2);
              final dotColor = c.hasReply ? _green : _amber;
              return Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(top: 4),
                          decoration: BoxDecoration(
                            color: dotColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.title,
                                style: TextStyle(
                                  color: t.text,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                c.submittedBy,
                                style: TextStyle(color: t.sub, fontSize: 10.5),
                              ),
                              if (c.content.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  c.content,
                                  style: TextStyle(
                                    color: t.sub.withOpacity(0.7),
                                    fontSize: 10,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: dotColor.withOpacity(0.13),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                c.hasReply ? 'Replied' : 'Pending',
                                style: TextStyle(
                                  color: dotColor,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              c.date,
                              style: TextStyle(color: t.sub, fontSize: 9.5),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (!last) Divider(color: t.border, height: 1),
                ],
              );
            }),
          const SizedBox(height: 4),
        ],
      ),
    );
  }

  // ── FEEDBACK SENTIMENT CARD ────────────────────────────────────────────────
  //
  // Shows whether the overall app feedback is positive, neutral, or negative
  // by analysing the text content of each feedback row.
  //
  // The query uses SELECT * so it works regardless of the text column name.
  // _extractFeedbackText() auto-detects whichever string column holds content.
  Widget _buildFeedbackSentimentCard() {
    final total = _totalFeedbacks;
    final posFrac = total > 0 ? _positiveFeedbacks / total : 0.0;
    final neuFrac = total > 0 ? _neutralFeedbacks / total : 0.0;
    final negFrac = total > 0 ? _negativeFeedbacks / total : 0.0;

    // ── Overall verdict ──────────────────────────────────────────────────────
    final String overallLabel;
    final Color overallColor;
    final IconData overallIcon;

    if (total == 0) {
      overallLabel = 'No Data Yet';
      overallColor = t.sub;
      overallIcon = Icons.sentiment_neutral_rounded;
    } else if (posFrac >= 0.6) {
      overallLabel = 'Mostly Positive';
      overallColor = _green;
      overallIcon = Icons.sentiment_very_satisfied_rounded;
    } else if (negFrac >= 0.5) {
      overallLabel = 'Needs Attention';
      overallColor = _red;
      overallIcon = Icons.sentiment_very_dissatisfied_rounded;
    } else if (posFrac > negFrac) {
      overallLabel = 'Generally Good';
      overallColor = _amber;
      overallIcon = Icons.sentiment_satisfied_rounded;
    } else if (negFrac > posFrac) {
      overallLabel = 'Mixed Feedback';
      overallColor = _amber;
      overallIcon = Icons.sentiment_dissatisfied_rounded;
    } else {
      overallLabel = 'Balanced';
      overallColor = _blue;
      overallIcon = Icons.sentiment_neutral_rounded;
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Header ────────────────────────────────────────────────────────────
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _amber.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.thumbs_up_down_rounded,
                  color: _amber,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App Rating',
                      style: TextStyle(
                        color: t.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Content-based sentiment',
                      style: TextStyle(color: t.sub, fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // ── Overall verdict banner ────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: overallColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: overallColor.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Column(
              children: [
                Icon(overallIcon, color: overallColor, size: 34),
                const SizedBox(height: 6),
                Text(
                  overallLabel,
                  style: TextStyle(
                    color: overallColor,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  total == 0
                      ? 'No feedback yet'
                      : 'Based on $total feedback${total == 1 ? '' : 's'}',
                  style: TextStyle(color: t.sub, fontSize: 10.5),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Positive bar ─────────────────────────────────────────────────────
          _SentimentBar(
            label: 'Positive',
            count: _positiveFeedbacks,
            fraction: posFrac,
            color: _green,
            icon: Icons.thumb_up_rounded,
            sub: t.sub,
            surfaceAlt: t.surfaceAlt,
          ),
          const SizedBox(height: 10),
          // ── Neutral bar ──────────────────────────────────────────────────────
          _SentimentBar(
            label: 'Neutral',
            count: _neutralFeedbacks,
            fraction: neuFrac,
            color: _blue,
            icon: Icons.thumbs_up_down_rounded,
            sub: t.sub,
            surfaceAlt: t.surfaceAlt,
          ),
          const SizedBox(height: 10),
          // ── Negative bar ─────────────────────────────────────────────────────
          _SentimentBar(
            label: 'Negative',
            count: _negativeFeedbacks,
            fraction: negFrac,
            color: _red,
            icon: Icons.thumb_down_rounded,
            sub: t.sub,
            surfaceAlt: t.surfaceAlt,
          ),

          // ── Debug hint (only shown when no text column was found) ─────────────
          if (total > 0 && _feedbackTextColumn.isEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: _amber.withOpacity(0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _amber.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: _amber,
                    size: 14,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'No text column detected. Add a "feedback_content" column to tbl_feedback for sentiment analysis.',
                      style: TextStyle(color: t.sub, fontSize: 9.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRecentPsyWidget() => Container(
    decoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: t.border, width: 1),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Psychologists',
                style: TextStyle(
                  color: t.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _selectedNav = 1),
                child: _ViewAllBtn(color: _accent),
              ),
            ],
          ),
        ),
        Divider(color: t.border, height: 1),
        if (_recentPsy.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'No data',
              style: TextStyle(color: t.sub, fontSize: 12),
            ),
          )
        else
          ..._recentPsy.asMap().entries.map((e) {
            final p = e.value;
            final last = e.key == _recentPsy.length - 1;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.color.withOpacity(0.15),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.color.withOpacity(0.4),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            p.initials,
                            style: TextStyle(
                              color: p.color,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              p.qualification,
                              style: TextStyle(color: t.sub, fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: (p.status == 'Active' ? _green : _amber)
                                  .withOpacity(0.13),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              p.status,
                              style: TextStyle(
                                color: p.status == 'Active' ? _green : _amber,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${p.sessions} appts',
                            style: TextStyle(color: t.sub, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!last) Divider(color: t.border, height: 1),
              ],
            );
          }),
      ],
    ),
  );

  Widget _buildRecentParentsWidget() => Container(
    decoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: t.border, width: 1),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recent Parents',
                style: TextStyle(
                  color: t.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _selectedNav = 2),
                child: _ViewAllBtn(color: _green),
              ),
            ],
          ),
        ),
        Divider(color: t.border, height: 1),
        if (_recentPar.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              'No data',
              style: TextStyle(color: t.sub, fontSize: 12),
            ),
          )
        else
          ..._recentPar.asMap().entries.map((e) {
            final p = e.value;
            final last = e.key == _recentPar.length - 1;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: p.color.withOpacity(0.15),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.color.withOpacity(0.4),
                            width: 1.5,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            p.initials,
                            style: TextStyle(
                              color: p.color,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.name,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Child: ${p.childName}',
                              style: TextStyle(color: t.sub, fontSize: 11),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: (p.status == 'Active' ? _green : _red)
                                  .withOpacity(0.13),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              p.status,
                              style: TextStyle(
                                color: p.status == 'Active' ? _green : _red,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Joined ${p.joined}',
                            style: TextStyle(color: t.sub, fontSize: 10),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!last) Divider(color: t.border, height: 1),
              ],
            );
          }),
      ],
    ),
  );

  Widget _buildRecentActivityWidget() => Container(
    decoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: t.border, width: 1),
    ),
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 14),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.timeline_rounded,
                  color: _blue,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Recent Activity',
                style: TextStyle(
                  color: t.text,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        Divider(color: t.border, height: 1),
        if (_recentActivity.isEmpty)
          Padding(
            padding: const EdgeInsets.all(20),
            child: _emptyStateRow(
              'No recent activity',
              Icons.timeline_rounded,
              _blue,
            ),
          )
        else
          ..._recentActivity.asMap().entries.map((e) {
            final a = e.value;
            final last = e.key == _recentActivity.length - 1;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 11,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: a.color.withOpacity(0.13),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(a.icon, color: a.color, size: 16),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.title,
                              style: TextStyle(
                                color: t.text,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              a.subtitle,
                              style: TextStyle(color: t.sub, fontSize: 10.5),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        _ago(a.time),
                        style: TextStyle(
                          color: t.sub.withOpacity(0.7),
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!last) Divider(color: t.border, height: 1),
              ],
            );
          }),
      ],
    ),
  );

  // ── Helpers ────────────────────────────────────────────────────────────────
  Widget _emptyCard(String title, String message) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: t.border, width: 1),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: t.text,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(message, style: TextStyle(color: t.sub, fontSize: 12)),
        ),
        const SizedBox(height: 20),
      ],
    ),
  );

  Widget _emptyStateRow(String msg, IconData icon, Color color) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Icon(icon, color: color.withOpacity(0.5), size: 18),
      const SizedBox(width: 8),
      Text(msg, style: TextStyle(color: t.sub, fontSize: 12)),
    ],
  );
}

// ─── Sentiment bar ────────────────────────────────────────────────────────────
class _SentimentBar extends StatelessWidget {
  final String label;
  final int count;
  final double fraction;
  final Color color, sub, surfaceAlt;
  final IconData icon;
  const _SentimentBar({
    required this.label,
    required this.count,
    required this.fraction,
    required this.color,
    required this.icon,
    required this.sub,
    required this.surfaceAlt,
  });
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: color, size: 14),
      const SizedBox(width: 6),
      SizedBox(
        width: 52,
        child: Text(
          label,
          style: TextStyle(
            color: sub,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: fraction,
            backgroundColor: surfaceAlt,
            valueColor: AlwaysStoppedAnimation(color),
            minHeight: 7,
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 24,
        child: Text(
          '$count',
          style: TextStyle(
            color: sub,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
          textAlign: TextAlign.right,
        ),
      ),
      const SizedBox(width: 4),
      SizedBox(
        width: 32,
        child: Text(
          '${(fraction * 100).toStringAsFixed(0)}%',
          style: TextStyle(
            color: color,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.right,
        ),
      ),
    ],
  );
}

// ─── Menu tile ────────────────────────────────────────────────────────────────
class _MenuTile extends StatefulWidget {
  final IconData icon;
  final String label;
  final Color color, text;
  final VoidCallback onTap;
  const _MenuTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.text,
    required this.onTap,
  });
  @override
  State<_MenuTile> createState() => _MenuTileState();
}

class _MenuTileState extends State<_MenuTile> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hover = true),
    onExit: (_) => setState(() => _hover = false),
    child: GestureDetector(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        color: _hover ? widget.color.withOpacity(0.09) : Colors.transparent,
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: widget.color.withOpacity(0.12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(widget.icon, color: widget.color, size: 15),
            ),
            const SizedBox(width: 10),
            Text(
              widget.label,
              style: TextStyle(
                color: widget.text,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

// ─── Password field ───────────────────────────────────────────────────────────
class _PwField extends StatelessWidget {
  final TextEditingController ctrl;
  final String label;
  final bool obscure;
  final VoidCallback onToggle;
  final AdminTheme t;
  const _PwField({
    required this.ctrl,
    required this.label,
    required this.obscure,
    required this.onToggle,
    required this.t,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          color: t.sub,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      const SizedBox(height: 7),
      TextField(
        controller: ctrl,
        obscureText: obscure,
        style: TextStyle(color: t.text, fontSize: 13),
        decoration: InputDecoration(
          filled: true,
          fillColor: t.surfaceAlt,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 13,
          ),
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
            borderSide: const BorderSide(color: AdminTheme.accent, width: 1.5),
          ),
          suffixIcon: GestureDetector(
            onTap: onToggle,
            child: Icon(
              obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: t.sub,
              size: 17,
            ),
          ),
        ),
      ),
    ],
  );
}

// ─── Notification tile ────────────────────────────────────────────────────────
class _NotifTile extends StatelessWidget {
  final _AppNotification n;
  final Color text, sub, surfaceAlt, border;
  const _NotifTile({
    required this.n,
    required this.text,
    required this.sub,
    required this.surfaceAlt,
    required this.border,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    color: n.read ? Colors.transparent : n.color.withOpacity(0.04),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: n.color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(n.icon, color: n.color, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      n.title,
                      style: TextStyle(
                        color: text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (!n.read)
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: n.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(n.body, style: TextStyle(color: sub, fontSize: 11.5)),
              const SizedBox(height: 5),
              Text(
                _ago(n.time),
                style: TextStyle(color: sub.withOpacity(0.6), fontSize: 10.5),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

// ─── Toast banner ─────────────────────────────────────────────────────────────
class _ToastBanner extends StatefulWidget {
  final _AppNotification notification;
  final bool darkMode;
  final VoidCallback onDismiss;
  const _ToastBanner({
    required this.notification,
    required this.darkMode,
    required this.onDismiss,
  });
  @override
  State<_ToastBanner> createState() => _ToastBannerState();
}

class _ToastBannerState extends State<_ToastBanner>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<Offset> _slide;
  late Animation<double> _fade;
  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = Tween<double>(
      begin: 0,
      end: 1,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notification;
    final bg = widget.darkMode ? const Color(0xFF1E2535) : Colors.white;
    final tcol = widget.darkMode ? _textWhite : _textDark;
    final scol = widget.darkMode ? AdminTheme.subDark : AdminTheme.subLight;
    return Positioned(
      top: 16,
      right: 16,
      left: 226,
      child: SlideTransition(
        position: _slide,
        child: FadeTransition(
          opacity: _fade,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: n.color.withOpacity(0.4), width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: n.color.withOpacity(0.18),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: n.color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(n.icon, color: n.color, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          n.title,
                          style: TextStyle(
                            color: tcol,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          n.body,
                          style: TextStyle(color: scol, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: widget.onDismiss,
                    child: Icon(Icons.close_rounded, color: scol, size: 16),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Shared helpers ───────────────────────────────────────────────────────────
class _Legend extends StatelessWidget {
  final Color color, sub;
  final String label;
  const _Legend({required this.color, required this.label, required this.sub});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: TextStyle(color: sub, fontSize: 11)),
    ],
  );
}

class _ViewAllBtn extends StatelessWidget {
  final Color color;
  const _ViewAllBtn({required this.color});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: color.withOpacity(0.13),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: color.withOpacity(0.3), width: 1),
    ),
    child: Text(
      'View All',
      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600),
    ),
  );
}

class _StatPill extends StatelessWidget {
  final String label;
  final int value;
  final Color color;
  const _StatPill({
    required this.label,
    required this.value,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25), width: 1),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: color.withOpacity(0.8),
              fontSize: 9.5,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
