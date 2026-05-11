import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/theme_provider.dart';

class Complaint extends StatefulWidget {
  const Complaint({super.key});

  @override
  State<Complaint> createState() => _ComplaintState();
}

class _ComplaintState extends State<Complaint> with AdminThemeMixin {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _complaints = [];
  bool _isLoading = true;
  String? _error;

  AdminTheme get t => AdminTheme.instance;

  static const _blue = AdminTheme.accent;
  static const _green = AdminTheme.green;
  static const _red = AdminTheme.red;
  static const _amber = AdminTheme.amber;

  @override
  void initState() {
    super.initState();
    _fetchComplaints();
  }

  Future<void> _fetchComplaints() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _supabase
          .from('tbl_complaint')
          .select('''
            complaint_id,
            complaint_date,
            complaint_title,
            complaint_content,
            complaint_replay,
            parent_id,
            psychologist_id,
            tbl_parent ( parent_name ),
            tbl_psychologist ( psychologist_name )
          ''')
          .order('complaint_date', ascending: false);
      setState(() {
        _complaints = List<Map<String, dynamic>>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  String _resolveName(Map<String, dynamic> row) {
    final parent = row['tbl_parent'];
    final psychologist = row['tbl_psychologist'];
    if (parent != null && parent['parent_name'] != null)
      return parent['parent_name'] as String;
    if (psychologist != null && psychologist['psychologist_name'] != null)
      return psychologist['psychologist_name'] as String;
    return 'Unknown';
  }

  String _resolveRole(Map<String, dynamic> row) {
    if (row['parent_id'] != null) return 'Parent';
    if (row['psychologist_id'] != null) return 'Psychologist';
    return '';
  }

  String _formatDate(dynamic date) {
    if (date == null) return '—';
    try {
      final d = DateTime.parse(date.toString());
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year.toString().substring(2)}';
    } catch (_) {
      return date.toString();
    }
  }

  Future<void> _deleteComplaint(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(t: t),
    );
    if (confirm != true) return;
    try {
      await _supabase.from('tbl_complaint').delete().eq('complaint_id', id);
      _fetchComplaints();
      if (mounted) _showSnack('Complaint deleted successfully', _green);
    } catch (e) {
      if (mounted) _showSnack('Delete failed: $e', _red);
    }
  }

  Future<void> _replyComplaint(Map<String, dynamic> row) async {
    final existing = row['complaint_replay'] as String?;
    final ctrl = TextEditingController(text: existing ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (_) => _ReplyDialog(controller: ctrl, existing: existing, t: t),
    );
    if (result == null) return;
    try {
      await _supabase
          .from('tbl_complaint')
          .update({'complaint_replay': result})
          .eq('complaint_id', row['complaint_id']);
      _fetchComplaints();
      if (mounted) _showSnack('Reply saved successfully', _green);
    } catch (e) {
      if (mounted) _showSnack('Reply failed: $e', _red);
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

  void _viewDetail(Map<String, dynamic> row) {
    showDialog(
      context: context,
      builder: (_) => _DetailDialog(
        row: row,
        formatDate: _formatDate,
        resolveName: _resolveName,
        resolveRole: _resolveRole,
        t: t,
      ),
    );
  }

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
              color: _blue.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _blue.withOpacity(0.2)),
            ),
            child: const Icon(Icons.inbox_rounded, color: _blue, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Complaints',
                style: TextStyle(
                  color: t.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Manage and respond to submitted complaints',
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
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
                  Icon(Icons.list_alt_rounded, color: t.sub, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    '${_complaints.length} Total',
                    style: TextStyle(color: t.sub, fontSize: 13),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _fetchComplaints,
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
            const CircularProgressIndicator(color: _blue, strokeWidth: 2.5),
            const SizedBox(height: 16),
            Text(
              'Loading complaints...',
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
              'Failed to load complaints',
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
              onPressed: _fetchComplaints,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Try Again'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _blue,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    if (_complaints.isEmpty)
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, color: t.sub.withOpacity(0.3), size: 48),
            const SizedBox(height: 16),
            Text(
              'No complaints found',
              style: TextStyle(
                color: t.sub,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'All clear!',
              style: TextStyle(color: t.sub.withOpacity(0.5), fontSize: 13),
            ),
          ],
        ),
      );
    return _buildTable();
  }

  Widget _buildTable() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: t.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                border: Border(bottom: BorderSide(color: t.border)),
              ),
              child: Row(
                children: [
                  _hCell('Sl No', flex: 1),
                  _hCell('Date', flex: 2),
                  _hCell('Title', flex: 3),
                  _hCell('Content', flex: 4),
                  _hCell('Sender', flex: 3),
                  _hCell('Actions', flex: 3, align: TextAlign.center),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: _complaints.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: t.border),
                itemBuilder: (_, i) => _buildRow(_complaints[i], i),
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

  Widget _buildRow(Map<String, dynamic> row, int index) {
    final name = _resolveName(row);
    final role = _resolveRole(row);
    final roleColor = role == 'Parent' ? _amber : _blue;
    final hasReply =
        row['complaint_replay'] != null &&
        (row['complaint_replay'] as String).isNotEmpty;

    return InkWell(
      onTap: () => _viewDetail(row),
      hoverColor: t.text.withOpacity(0.02),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          children: [
            Expanded(
              flex: 1,
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: _blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                _formatDate(row['complaint_date']),
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ),
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      row['complaint_title'] ?? '—',
                      style: TextStyle(
                        color: t.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (hasReply) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: _green.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        'Replied',
                        style: TextStyle(
                          color: _green,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              flex: 4,
              child: Text(
                row['complaint_content'] ?? '—',
                style: TextStyle(color: t.sub, fontSize: 13),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Expanded(
              flex: 3,
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: roleColor.withOpacity(0.15),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: roleColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            color: t.text,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (role.isNotEmpty)
                          Text(
                            role,
                            style: TextStyle(
                              color: roleColor,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _Btn(
                    label: hasReply ? 'Edit Reply' : 'Reply',
                    icon: Icons.reply_rounded,
                    color: _blue,
                    onTap: () => _replyComplaint(row),
                  ),
                  const SizedBox(width: 8),
                  _Btn(
                    label: 'Delete',
                    icon: Icons.delete_outline_rounded,
                    color: _red,
                    onTap: () => _deleteComplaint(row['complaint_id'] as int),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _Btn({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(8),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class _ConfirmDialog extends StatelessWidget {
  final AdminTheme t;
  const _ConfirmDialog({required this.t});
  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: t.surfaceAlt,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: Text(
      'Delete Complaint',
      style: TextStyle(
        color: t.text,
        fontWeight: FontWeight.w700,
        fontSize: 17,
      ),
    ),
    content: Text(
      'Are you sure? This cannot be undone.',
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
          backgroundColor: AdminTheme.red,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: const Text('Delete'),
      ),
    ],
  );
}

class _ReplyDialog extends StatelessWidget {
  final TextEditingController controller;
  final String? existing;
  final AdminTheme t;
  const _ReplyDialog({
    required this.controller,
    this.existing,
    required this.t,
  });
  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: t.surfaceAlt,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    title: Text(
      existing != null ? 'Edit Reply' : 'Reply to Complaint',
      style: TextStyle(
        color: t.text,
        fontWeight: FontWeight.w700,
        fontSize: 17,
      ),
    ),
    content: SizedBox(
      width: 420,
      child: TextField(
        controller: controller,
        maxLines: 5,
        style: TextStyle(color: t.text, fontSize: 14),
        decoration: InputDecoration(
          hintText: 'Write your reply here...',
          hintStyle: TextStyle(color: t.sub.withOpacity(0.4)),
          filled: true,
          fillColor: t.surface,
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
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('Cancel', style: TextStyle(color: t.sub)),
      ),
      ElevatedButton(
        onPressed: () => Navigator.pop(context, controller.text.trim()),
        style: ElevatedButton.styleFrom(
          backgroundColor: AdminTheme.accent,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
        child: Text(existing != null ? 'Update Reply' : 'Send Reply'),
      ),
    ],
  );
}

class _DetailDialog extends StatelessWidget {
  final Map<String, dynamic> row;
  final String Function(dynamic) formatDate;
  final String Function(Map<String, dynamic>) resolveName;
  final String Function(Map<String, dynamic>) resolveRole;
  final AdminTheme t;
  const _DetailDialog({
    required this.row,
    required this.formatDate,
    required this.resolveName,
    required this.resolveRole,
    required this.t,
  });
  @override
  Widget build(BuildContext context) {
    final name = resolveName(row);
    final role = resolveRole(row);
    final hasReply =
        row['complaint_replay'] != null &&
        (row['complaint_replay'] as String).isNotEmpty;
    return AlertDialog(
      backgroundColor: t.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.inbox_rounded, color: AdminTheme.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              row['complaint_title'] ?? 'Detail',
              style: TextStyle(
                color: t.text,
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _r('Date', formatDate(row['complaint_date'])),
              _r('Sender', '$name ($role)'),
              const SizedBox(height: 12),
              _label('Content'),
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: t.border),
                ),
                child: Text(
                  row['complaint_content'] ?? '—',
                  style: TextStyle(
                    color: t.text.withOpacity(0.75),
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ),
              if (hasReply) ...[
                const SizedBox(height: 16),
                _label('Admin Reply'),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AdminTheme.green.withOpacity(0.06),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AdminTheme.green.withOpacity(0.2),
                    ),
                  ),
                  child: Text(
                    row['complaint_replay'] as String,
                    style: TextStyle(
                      color: t.text.withOpacity(0.75),
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Close', style: TextStyle(color: t.sub)),
        ),
      ],
    );
  }

  Widget _r(String l, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 70,
          child: Text(
            l,
            style: TextStyle(
              color: t.sub,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            color: t.text,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
  Widget _label(String s) => Text(
    s.toUpperCase(),
    style: TextStyle(
      color: t.sub.withOpacity(0.5),
      fontSize: 10,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.8,
    ),
  );
}
