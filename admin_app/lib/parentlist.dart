import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/theme_provider.dart';

class Parentlist extends StatefulWidget {
  const Parentlist({super.key});

  @override
  State<Parentlist> createState() => _ParentlistState();
}

class _ParentlistState extends State<Parentlist> with AdminThemeMixin {
  final _supabase = Supabase.instance.client;

  List<Map<String, dynamic>> _parents = [];
  bool _isLoading = true;
  String? _error;
  String _search = '';

  AdminTheme get t => AdminTheme.instance;

  static const _accent = AdminTheme.accent;
  static const _green = AdminTheme.green;
  static const _red = AdminTheme.red;
  static const _amber = AdminTheme.amber;

  static const _avatarPalette = [
    AdminTheme.accent,
    AdminTheme.green,
    AdminTheme.amber,
    AdminTheme.red,
    Color(0xFF38BDF8),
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

  @override
  void initState() {
    super.initState();
    _fetchParents();
  }

  Future<void> _fetchParents() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _supabase
          .from('tbl_parent')
          .select()
          .order('created_at', ascending: false);
      setState(() {
        _parents = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteParent(dynamic id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: t.surfaceAlt,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          'Remove Parent',
          style: TextStyle(
            color: t.text,
            fontWeight: FontWeight.w700,
            fontSize: 17,
          ),
        ),
        content: Text(
          'Are you sure you want to remove $name from the platform?',
          style: TextStyle(color: t.sub, fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text('Cancel', style: TextStyle(color: t.sub)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: _red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _supabase.from('tbl_parent').delete().eq('parent_id', id);
      if (mounted) _showSnack('$name removed successfully', _green);
      _fetchParents();
    } catch (e) {
      if (mounted) _showSnack('Error: $e', _red);
    }
  }

  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _formatDate(String? raw) {
    if (raw == null || raw.length < 10) return '—';
    try {
      final d = DateTime.parse(raw);
      const months = [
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
      return '${months[d.month - 1]} ${d.day}, ${d.year}';
    } catch (_) {
      return raw.substring(0, 10);
    }
  }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _parents;
    final q = _search.toLowerCase();
    return _parents
        .where(
          (p) =>
              (p['parent_name'] ?? '').toLowerCase().contains(q) ||
              (p['parent_email'] ?? '').toLowerCase().contains(q) ||
              (p['parent_contact'] ?? '').toLowerCase().contains(q),
        )
        .toList();
  }

  // ── Build ──────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          _buildHeader(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _green.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _green.withOpacity(0.25)),
            ),
            child: const Icon(
              Icons.people_alt_rounded,
              color: _green,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Parents',
                style: TextStyle(
                  color: t.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'All registered parents on the platform',
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
          // Search box
          SizedBox(
            width: 240,
            child: TextField(
              onChanged: (v) => setState(() => _search = v),
              style: TextStyle(color: t.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Search by name / email...',
                hintStyle: TextStyle(
                  color: t.sub.withOpacity(0.5),
                  fontSize: 13,
                ),
                prefixIcon: Icon(Icons.search_rounded, color: t.sub, size: 18),
                filled: true,
                fillColor: t.surfaceAlt,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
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
                  borderSide: const BorderSide(color: _accent, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          if (!_isLoading && _error == null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.people_outline_rounded, color: t.sub, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    '${_filtered.length} of ${_parents.length}',
                    style: TextStyle(color: t.sub, fontSize: 13),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 8),
          IconButton(
            onPressed: _fetchParents,
            icon: Icon(Icons.refresh_rounded, color: t.sub, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: t.surfaceAlt,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: t.border),
              ),
            ),
            tooltip: 'Refresh',
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: _green, strokeWidth: 2.5),
            const SizedBox(height: 16),
            Text(
              'Loading parents...',
              style: TextStyle(color: t.sub, fontSize: 14),
            ),
          ],
        ),
      );

    if (_error != null)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline_rounded,
                color: _red,
                size: 32,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Failed to load parents',
              style: TextStyle(
                color: t.text,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(_error!, style: TextStyle(color: t.sub, fontSize: 13)),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _fetchParents,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );

    if (_filtered.isEmpty)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.people_outline_rounded,
              color: t.sub.withOpacity(0.3),
              size: 48,
            ),
            const SizedBox(height: 16),
            Text(
              _search.isEmpty
                  ? 'No parents found'
                  : 'No results for "$_search"',
              style: TextStyle(
                color: t.sub,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                border: Border(bottom: BorderSide(color: t.border)),
              ),
              child: Row(
                children: [
                  _hCell('No', flex: 1),
                  _hCell('Name', flex: 3),
                  _hCell('Email', flex: 3),
                  _hCell('Contact', flex: 2),
                  _hCell('Address', flex: 3),
                  _hCell('Status', flex: 2),
                  _hCell('Joined', flex: 2),
                  _hCell('Action', flex: 1, align: TextAlign.center),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: _filtered.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: t.border),
                itemBuilder: (_, i) => _buildRow(_filtered[i], i),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(Map<String, dynamic> item, int index) {
    final name = item['parent_name']?.toString() ?? 'N/A';
    final status = ((item['parent_status'] as num?)?.toInt() ?? 0) == 1;
    final avatarColor = _avatarColor(index);
    final statusColor = status ? _green : _amber;

    return InkWell(
      hoverColor: t.text.withOpacity(0.02),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          children: [
            // No
            Expanded(
              flex: 1,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: _green.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: _green,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),

            // Name + avatar
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: avatarColor.withOpacity(0.15),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: avatarColor.withOpacity(0.4),
                        width: 1.5,
                      ),
                    ),
                    child: Center(
                      child: Text(
                        _initials(name),
                        style: TextStyle(
                          color: avatarColor,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      name,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),

            // Email
            Expanded(
              flex: 3,
              child: Text(
                item['parent_email']?.toString() ?? '—',
                style: TextStyle(color: t.sub, fontSize: 13),
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Contact
            Expanded(
              flex: 2,
              child: Text(
                item['parent_contact']?.toString() ?? '—',
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ),

            // Address
            Expanded(
              flex: 3,
              child: Text(
                item['parent_address']?.toString() ?? '—',
                style: TextStyle(color: t.sub, fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),

            // Status
            Expanded(
              flex: 2,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: statusColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      status ? 'Active' : 'Inactive',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Joined
            Expanded(
              flex: 2,
              child: Text(
                _formatDate(item['created_at']?.toString()),
                style: TextStyle(color: t.sub, fontSize: 12),
              ),
            ),

            // Delete
            Expanded(
              flex: 1,
              child: Center(
                child: Tooltip(
                  message: 'Remove parent',
                  child: InkWell(
                    onTap: () => _deleteParent(item['parent_id'], name),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: _red.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _red.withOpacity(0.25)),
                      ),
                      child: const Icon(
                        Icons.delete_outline_rounded,
                        color: _red,
                        size: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hCell(
    String text, {
    int flex = 1,
    TextAlign align = TextAlign.left,
  }) => Expanded(
    flex: flex,
    child: Text(
      text.toUpperCase(),
      textAlign: align,
      style: TextStyle(
        color: t.sub.withOpacity(0.6),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    ),
  );
}
