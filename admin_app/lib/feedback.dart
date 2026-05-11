import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/theme_provider.dart';

class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key});

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<FeedbackPage> with AdminThemeMixin {
  final _supabase = Supabase.instance.client;
  List<Map<String, dynamic>> _feedbacks = [];
  bool _isLoading = true;
  String? _error;

  AdminTheme get t => AdminTheme.instance;

  // Colour shorthands
  static const _blue = AdminTheme.accent;
  static const _green = AdminTheme.green;
  static const _red = AdminTheme.red;
  static const _amber = AdminTheme.amber;

  @override
  void initState() {
    super.initState();
    _fetchFeedbacks();
  }

  Future<void> _fetchFeedbacks() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final data = await _supabase
          .from('tbl_feedback')
          .select('''
            feedback_id,
            feedback_date,
            feedback_content,
            parent_id,
            psychologist_id,
            tbl_parent ( parent_name ),
            tbl_psychologist ( psychologist_name )
          ''')
          .order('feedback_date', ascending: false);
      setState(() {
        _feedbacks = List<Map<String, dynamic>>.from(data);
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

  Future<void> _delete(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(t: t),
    );
    if (confirm != true) return;
    try {
      await _supabase.from('tbl_feedback').delete().eq('feedback_id', id);
      _fetchFeedbacks();
      if (mounted) _showSnack('Feedback deleted', _green);
    } catch (e) {
      if (mounted) _showSnack('Delete failed: $e', _red);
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
              color: _green.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _green.withOpacity(0.2)),
            ),
            child: const Icon(
              Icons.chat_bubble_outline_rounded,
              color: _green,
              size: 22,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Feedback',
                style: TextStyle(
                  color: t.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'View and manage submitted feedback',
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
                    '${_feedbacks.length} Total',
                    style: TextStyle(color: t.sub, fontSize: 13),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _fetchFeedbacks,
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
    if (_isLoading) return _buildLoader();
    if (_error != null) return _buildError();
    if (_feedbacks.isEmpty) return _buildEmpty();
    return _buildTable();
  }

  Widget _buildLoader() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(color: _green, strokeWidth: 2.5),
        const SizedBox(height: 16),
        Text(
          'Loading feedback...',
          style: TextStyle(color: t.sub, fontSize: 14),
        ),
      ],
    ),
  );

  Widget _buildError() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _red.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.error_outline_rounded, color: _red, size: 32),
        ),
        const SizedBox(height: 16),
        Text(
          'Failed to load feedback',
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
          onPressed: _fetchFeedbacks,
          icon: const Icon(Icons.refresh_rounded, size: 16),
          label: const Text('Try Again'),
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

  Widget _buildEmpty() => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.chat_bubble_outline_rounded,
          color: t.sub.withOpacity(0.3),
          size: 48,
        ),
        const SizedBox(height: 16),
        Text(
          'No feedback yet',
          style: TextStyle(
            color: t.sub,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'No feedback has been submitted yet.',
          style: TextStyle(color: t.sub.withOpacity(0.5), fontSize: 13),
        ),
      ],
    ),
  );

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
                  _headerCell('Sl No', flex: 1),
                  _headerCell('Date', flex: 2),
                  _headerCell('Content', flex: 6),
                  _headerCell('Sender', flex: 3),
                  _headerCell('Action', flex: 2, align: TextAlign.center),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: _feedbacks.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: t.border),
                itemBuilder: (_, i) => _buildRow(_feedbacks[i], i),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(
    String text, {
    int flex = 1,
    TextAlign align = TextAlign.left,
  }) {
    return Expanded(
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

  Widget _buildRow(Map<String, dynamic> row, int index) {
    final name = _resolveName(row);
    final role = _resolveRole(row);
    final roleColor = role == 'Parent' ? _amber : _blue;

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
                  color: _green.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(7),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${index + 1}',
                  style: const TextStyle(
                    color: _green,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
            Expanded(
              flex: 2,
              child: Text(
                _formatDate(row['feedback_date']),
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ),
            Expanded(
              flex: 6,
              child: Text(
                row['feedback_content'] ?? '—',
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
              flex: 2,
              child: Center(
                child: InkWell(
                  onTap: () => _delete(row['feedback_id'] as int),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _red.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: _red.withOpacity(0.25)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          color: _red,
                          size: 13,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'Delete',
                          style: TextStyle(
                            color: _red,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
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
}

class _ConfirmDialog extends StatelessWidget {
  final AdminTheme t;
  const _ConfirmDialog({required this.t});
  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: t.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Delete Feedback',
        style: TextStyle(
          color: t.text,
          fontWeight: FontWeight.w700,
          fontSize: 17,
        ),
      ),
      content: Text(
        'Are you sure you want to delete this feedback? This cannot be undone.',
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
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
    final roleColor = role == 'Parent' ? AdminTheme.amber : AdminTheme.accent;
    return AlertDialog(
      backgroundColor: t.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(
            Icons.chat_bubble_outline_rounded,
            color: AdminTheme.green,
            size: 20,
          ),
          const SizedBox(width: 10),
          Text(
            'Feedback Detail',
            style: TextStyle(
              color: t.text,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _detailRow('Date', formatDate(row['feedback_date'])),
            _detailRow('Sender', name),
            _detailRow('Role', role),
            const SizedBox(height: 14),
            Text(
              'CONTENT',
              style: TextStyle(
                color: t.sub.withOpacity(0.5),
                fontSize: 10,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: Text(
                row['feedback_content'] ?? '—',
                style: TextStyle(
                  color: t.text.withOpacity(0.8),
                  fontSize: 14,
                  height: 1.6,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: roleColor.withOpacity(0.15),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : '?',
                    style: TextStyle(
                      color: roleColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        color: t.text,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      role,
                      style: TextStyle(
                        color: roleColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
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

  Widget _detailRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      children: [
        SizedBox(
          width: 60,
          child: Text(
            label,
            style: TextStyle(
              color: t.sub,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: t.text,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    ),
  );
}
