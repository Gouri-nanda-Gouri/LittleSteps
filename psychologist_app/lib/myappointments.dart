import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:psychologist_app/viewparent.dart';

// ── Theme palette ──────────────────────────────────────────────────────────────
class _T {
  static const deep = Color(0xFF2D1B5E);
  static const primary = Color(0xFF7B5EA7);
  static const medium = Color(0xFFA688D4);
  static const soft = Color(0xFFD4C4EE);
  static const background = Color(0xFFF0EBF9);
  static const surface = Color(0xFFFFFFFF);
  static const inkDark = Color(0xFF2D1B5E);
  static const inkMuted = Color(0xFF7B6A9A);
  static const rule = Color(0xFFE6DDF5);
}

class Myappointments extends StatefulWidget {
  const Myappointments({super.key});

  @override
  State<Myappointments> createState() => _MyappointmentsState();
}

class _MyappointmentsState extends State<Myappointments>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;

  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> previousAppointments = [];

  final Set<String> _selectedIds = {};
  bool _isSelectionMode = false;
  bool _isLoading = true;

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchAppointments();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // ── Data ───────────────────────────────────────────────────────────────────

  Future<void> fetchAppointments() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _selectedIds.clear();
      _isSelectionMode = false;
    });
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final response = await supabase
          .from('tbl_appointment')
          .select('*, parent:tbl_parent(*)')
          .eq('psychologist_id', user.id)
          .order('appointment_date', ascending: true);

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final List<Map<String, dynamic>> processed = (response as List).map((
        appt,
      ) {
        appt['payment_status'] =
            int.tryParse(appt['payment_status']?.toString() ?? '0') ?? 0;
        return Map<String, dynamic>.from(appt);
      }).toList();

      if (mounted) {
        setState(() {
          upcomingAppointments = processed.where((appt) {
            final date = DateTime.parse(appt['appointment_date']);
            return DateTime(
                  date.year,
                  date.month,
                  date.day,
                ).isAtSameMomentAs(today) ||
                date.isAfter(now);
          }).toList();
          previousAppointments = processed.where((appt) {
            final date = DateTime.parse(appt['appointment_date']);
            return DateTime(date.year, date.month, date.day).isBefore(today);
          }).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching appointments: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteSelectedAppointments() async {
    final confirm = await _showConfirmDialog(
      title: "Delete Selected?",
      content: "This will permanently remove ${_selectedIds.length} record(s).",
    );
    if (confirm != true) return;

    setState(() => _isLoading = true);
    try {
      await supabase
          .from('tbl_appointment')
          .delete()
          .inFilter('appointment_id', _selectedIds.toList());
      if (mounted) {
        _showSnackBar("${_selectedIds.length} records deleted");
        fetchAppointments();
      }
    } catch (e) {
      debugPrint("Error deleting: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _isSelectionMode = false;
      } else {
        _selectedIds.add(id);
        _isSelectionMode = true;
      }
    });
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: _T.primary))
          : Column(
              children: [
                _buildTabBar(),
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      _buildListView(
                        upcomingAppointments,
                        "No upcoming sessions",
                        Icons.event_available_outlined,
                      ),
                      _buildListView(
                        previousAppointments,
                        "No past sessions",
                        Icons.history_rounded,
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _T.background,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: _isSelectionMode
          ? IconButton(
              icon: Icon(Icons.close_rounded, color: _T.inkDark),
              onPressed: () => setState(() {
                _isSelectionMode = false;
                _selectedIds.clear();
              }),
            )
          : IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: _T.inkDark,
                size: 18,
              ),
              onPressed: () => Navigator.pop(context),
            ),
      title: AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: _isSelectionMode
            ? Text(
                "${_selectedIds.length} Selected",
                key: const ValueKey('selection'),
                style: TextStyle(
                  color: _T.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                ),
              )
            : Text(
                "My Sessions",
                key: const ValueKey('title'),
                style: TextStyle(
                  color: _T.inkDark,
                  fontWeight: FontWeight.w800,
                  fontSize: 17,
                  letterSpacing: -0.3,
                ),
              ),
      ),
      centerTitle: true,
      actions: [
        if (_isSelectionMode)
          Container(
            margin: const EdgeInsets.only(right: 12),
            child: IconButton(
              icon: const Icon(
                Icons.delete_outline_rounded,
                color: Color(0xFFEF5350),
              ),
              onPressed: _deleteSelectedAppointments,
            ),
          ),
      ],
    );
  }

  Widget _buildTabBar() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _T.rule),
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_T.primary, _T.medium],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: _T.primary.withOpacity(0.3),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: Colors.white,
        unselectedLabelColor: _T.inkMuted,
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
        tabs: [
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.upcoming_rounded, size: 15),
                const SizedBox(width: 6),
                const Text("Upcoming"),
                if (upcomingAppointments.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _tabCountBadge(upcomingAppointments.length),
                ],
              ],
            ),
          ),
          Tab(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.history_rounded, size: 15),
                const SizedBox(width: 6),
                const Text("Past"),
                if (previousAppointments.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _tabCountBadge(previousAppointments.length),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabCountBadge(int count) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.25),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        "$count",
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
      ),
    );
  }

  // ── List ───────────────────────────────────────────────────────────────────

  Widget _buildListView(
    List<Map<String, dynamic>> list,
    String emptyMsg,
    IconData emptyIcon,
  ) {
    if (list.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: _T.surface,
                shape: BoxShape.circle,
                border: Border.all(color: _T.rule),
              ),
              child: Icon(emptyIcon, size: 30, color: _T.soft),
            ),
            const SizedBox(height: 14),
            Text(
              emptyMsg,
              style: TextStyle(
                color: _T.inkDark,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Nothing to show here",
              style: TextStyle(color: _T.inkMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final appt = list[index];
        final parentData = appt['parent'];
        final appointmentId = appt['appointment_id'].toString();
        final isSelected = _selectedIds.contains(appointmentId);
        final status = appt['appointment_status']?.toString() ?? '0';
        final date = DateTime.parse(appt['appointment_date']);

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onLongPress: () => _toggleSelection(appointmentId),
            onTap: () async {
              if (_isSelectionMode) {
                _toggleSelection(appointmentId);
              } else {
                if (status == '3') {
                  _showSnackBar("This slot is cancelled", isError: true);
                  return;
                }
                if (parentData != null) {
                  final result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => Viewparent(
                        parentData: parentData,
                        appointmentId: appointmentId,
                      ),
                    ),
                  );
                  if (result == true) fetchAppointments();
                }
              }
            },
            child: _buildAppointmentCard(
              parentName: parentData?['parent_name'] ?? "Parent",
              date: date,
              time: appt['appointment_time'] ?? "00:00",
              status: status,
              type: appt['appointment_type']?.toString() ?? '0',
              tokenNumber: appt['token_number']?.toString() ?? "",
              isSelected: isSelected,
              paymentStatus: appt['payment_status'] ?? 0,
            ),
          ),
        );
      },
    );
  }

  // ── Card ───────────────────────────────────────────────────────────────────

  Widget _buildAppointmentCard({
    required String parentName,
    required DateTime date,
    required String time,
    required String status,
    required String type,
    required String tokenNumber,
    required bool isSelected,
    required int paymentStatus,
  }) {
    final isCancelled = status == '3';

    // Status config
    final statusConfig = _statusConfig(status);

    // Type config
    final isOnline = type == '1';
    final typeColor = isOnline
        ? const Color(0xFF00BFA5)
        : const Color(0xFFFF7043);
    final typeIcon = isOnline
        ? Icons.videocam_rounded
        : Icons.location_on_rounded;
    final typeLabel = isOnline ? "Online" : "Offline";

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isSelected
            ? _T.primary.withOpacity(0.06)
            : isCancelled
            ? _T.background.withOpacity(0.5)
            : _T.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isSelected
              ? _T.primary.withOpacity(0.5)
              : isCancelled
              ? _T.rule
              : _T.rule,
          width: isSelected ? 1.5 : 1,
        ),
        boxShadow: isSelected || isCancelled
            ? []
            : [
                BoxShadow(
                  color: _T.soft.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar / selection indicator
          Stack(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: isCancelled
                      ? _T.background
                      : _T.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isCancelled ? Icons.block_rounded : Icons.person_rounded,
                  color: isCancelled ? _T.inkMuted : _T.primary,
                  size: 22,
                ),
              ),
              if (isSelected)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: _T.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: _T.surface, width: 1.5),
                    ),
                    child: const Icon(
                      Icons.check_rounded,
                      size: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),

          // Name + badges
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parentName,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: isCancelled ? _T.inkMuted : _T.inkDark,
                    letterSpacing: -0.2,
                    decoration: isCancelled ? TextDecoration.lineThrough : null,
                    decorationColor: _T.inkMuted,
                  ),
                ),
                const SizedBox(height: 7),
                Wrap(
                  spacing: 5,
                  runSpacing: 5,
                  children: [
                    _buildBadge(
                      statusConfig.label,
                      statusConfig.color,
                      icon: statusConfig.icon,
                    ),
                    _buildBadge(typeLabel, typeColor, icon: typeIcon),
                    if (paymentStatus == 1)
                      _buildBadge(
                        "Paid",
                        const Color(0xFF4CAF50),
                        icon: Icons.verified_rounded,
                      )
                    else if (!isCancelled)
                      _buildBadge(
                        "Unpaid",
                        const Color(0xFFFF7043),
                        icon: Icons.pending_outlined,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),

          // Date / time / token
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                DateFormat('MMM d').format(date),
                style: TextStyle(
                  color: isCancelled ? _T.inkMuted : _T.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                  letterSpacing: -0.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                DateFormat('EEE').format(date),
                style: TextStyle(color: _T.inkMuted, fontSize: 11),
              ),
              const SizedBox(height: 2),
              Row(
                children: [
                  Icon(Icons.access_time_rounded, size: 10, color: _T.inkMuted),
                  const SizedBox(width: 2),
                  Text(
                    time,
                    style: TextStyle(color: _T.inkMuted, fontSize: 11),
                  ),
                ],
              ),
              if (tokenNumber.isNotEmpty && !isCancelled) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF7043).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: const Color(0xFFFF7043).withOpacity(0.25),
                    ),
                  ),
                  child: Text(
                    "#$tokenNumber",
                    style: const TextStyle(
                      color: Color(0xFFFF7043),
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  ({String label, Color color, IconData icon}) _statusConfig(String status) {
    switch (status) {
      case '1':
        return (
          label: 'Accepted',
          color: const Color(0xFF4CAF50),
          icon: Icons.check_circle_outline_rounded,
        );
      case '2':
        return (
          label: 'Rejected',
          color: const Color(0xFFEF5350),
          icon: Icons.cancel_outlined,
        );
      case '3':
        return (
          label: 'Cancelled',
          color: _T.inkMuted,
          icon: Icons.block_rounded,
        );
      default:
        return (
          label: 'Pending',
          color: const Color(0xFFFF9800),
          icon: Icons.hourglass_top_rounded,
        );
    }
  }

  Widget _buildBadge(String label, Color color, {IconData? icon}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  // ── Dialog & SnackBar ──────────────────────────────────────────────────────

  Future<bool?> _showConfirmDialog({
    required String title,
    required String content,
  }) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: _T.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFEF5350),
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _T.inkDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                content,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: _T.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          color: _T.background,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: _T.rule),
                        ),
                        child: Center(
                          child: Text(
                            "Cancel",
                            style: TextStyle(
                              color: _T.inkMuted,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(ctx, true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFEF5350), Color(0xFFE57373)],
                          ),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Center(
                          child: Text(
                            "Delete",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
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

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 13)),
            ),
          ],
        ),
        backgroundColor: isError ? const Color(0xFFEF5350) : _T.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}
