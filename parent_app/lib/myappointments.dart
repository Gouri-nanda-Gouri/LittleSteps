import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:parent_app/payment.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'chat_page.dart';
import 'psychologistlist.dart';

class Myappointments extends StatefulWidget {
  const Myappointments({super.key});

  @override
  State<Myappointments> createState() => _MyappointmentsState();
}

class _MyappointmentsState extends State<Myappointments>
    with TickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;

  List<Map<String, dynamic>> upcomingAppointments = [];
  List<Map<String, dynamic>> previousAppointments = [];
  Set<String> selectedIds = {};
  bool _isLoading = true;
  bool _isSelectionMode = false;

  static const Color deep = Color(0xFF2D1B5E);
  static const Color primary = Color(0xFF7B5EA7);
  static const Color soft = Color(0xFFD4C4EE);
  static const Color background = Color(0xFFF0EBF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF2D1B5E);
  static const Color inkMuted = Color(0xFF7B6A9A);
  static const Color rule = Color(0xFFE6DDF5);
  static const Color danger = Color(0xFF9B3A5A);

  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    fetchAppointments();
  }

  Future<void> fetchAppointments() async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final response = await supabase
          .from('tbl_appointment')
          .select('''
          *,
          child_name,
          payment_status,
          payment_id,
          psychologist:tbl_psychologist(
            psychologist_id,
            psychologist_name,
            psychologist_photo,
            psychologist_qualification
          ),
          availability:tbl_availability(
            availability_id
          )
        ''')
          .eq('parent_id', user.id)
          .order('appointment_date', ascending: true);

      final List<dynamic> data = response;
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);

      final List<Map<String, dynamic>>
      processed = data.map<Map<String, dynamic>>((appt) {
        final availability = appt['availability'];
        // If the slot is missing from tbl_availability, mark as cancelled/expired
        if (availability == null) appt['appointment_status'] = 3;
        appt['payment_status'] ??= 0;

        return Map<String, dynamic>.from(appt);
      }).toList();

      // PARTITION SORT: Active (0,1) at top, Cancelled (2,3,5) at bottom
      processed.sort((a, b) {
        int sA = int.tryParse(a['appointment_status'].toString()) ?? 0;
        int sB = int.tryParse(b['appointment_status'].toString()) ?? 0;

        int weightA = (sA == 2 || sA == 3 || sA == 5) ? 1 : 0;
        int weightB = (sB == 2 || sB == 3 || sB == 5) ? 1 : 0;

        if (weightA != weightB) return weightA.compareTo(weightB);
        return a['appointment_date'].compareTo(b['appointment_date']);
      });

      setState(() {
        // Inside fetchAppointments setState...
        upcomingAppointments = processed.where((appt) {
          final status =
              int.tryParse(appt['appointment_status'].toString()) ?? 0;
          final date = DateTime.parse(appt['appointment_date']);
          final appointmentDay = DateTime(date.year, date.month, date.day);

          // Status 4 is "Dismissed/Archived" - do not show it
          bool isNotArchived = status != 4;
          bool isRelevant =
              appointmentDay.isAtSameMomentAs(today) || date.isAfter(now);

          return isNotArchived && isRelevant;
        }).toList();

        previousAppointments = processed.where((appt) {
          final status =
              int.tryParse(appt['appointment_status'].toString()) ?? 0;
          final date = DateTime.parse(appt['appointment_date']);
          final appointmentDay = DateTime(date.year, date.month, date.day);
          return appointmentDay.isBefore(today) && status != 4;
        }).toList();

        _isLoading = false;
      });
    } catch (e) {
      debugPrint("Fetch Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // UPDATED: Now updates status to 5 instead of deleting
  // UPDATED: This function now handles both initial cancellation AND "Dismissing" the overlay
  Future<void> _cancelAppointment(String id) async {
    try {
      // 1. Fetch current status and psychologist_id to send notification
      final currentData = await supabase
          .from('tbl_appointment')
          .select(
            'appointment_status, psychologist_id, appointment_date, appointment_time',
          )
          .eq('appointment_id', id)
          .single();

      int currentStatus =
          int.tryParse(currentData['appointment_status'].toString()) ?? 0;
      String psyId = currentData['psychologist_id'].toString();
      String date = currentData['appointment_date'] ?? "";
      String time = currentData['appointment_time'] ?? "";

      int newStatus;
      // If user clicks "Dismiss" on a card that is already cancelled (3 or 5)
      if (currentStatus == 3 || currentStatus == 5) {
        newStatus = 4; // Move to Archive/Hidden
      } else {
        newStatus = 5; // Initial cancellation by user

        // 2. ONLY send notification if this is a NEW cancellation (Status 5)
        // and not just a dismissal of an old card
        await supabase.from('tbl_notification').insert({
          'psychologist_id': psyId, // Recipient is the psychologist
          'notification_title': 'Appointment Cancelled 🛑',
          'notification_message':
              'A parent has cancelled their appointment scheduled for $date at $time.',
          'is_read': false,
          'created_at': DateTime.now().toIso8601String(),
        });
      }

      // 3. Update the appointment status
      await supabase
          .from('tbl_appointment')
          .update({'appointment_status': newStatus})
          .eq('appointment_id', id);

      _showSnackBar(newStatus == 4 ? "Dismissed" : "Cancelled", primary);
      fetchAppointments();
    } catch (e) {
      debugPrint("Update error: $e");
    }
  }

  Future<void> _deleteSelectedAppointments() async {
    final confirmed = await _showDeleteConfirmation(isMultiple: true);
    if (confirmed == true) {
      try {
        // Selection mode still allows hard delete if you wish,
        // or you can update multiple to status 5 here as well.
        await supabase
            .from('tbl_appointment')
            .delete()
            .inFilter('appointment_id', selectedIds.toList());
        setState(() {
          selectedIds.clear();
          _isSelectionMode = false;
        });
        _showSnackBar("Removed from list", primary);
        fetchAppointments();
      } catch (e) {
        _showSnackBar("Error deleting", danger);
      }
    }
  }

  Future<bool?> _showDeleteConfirmation({bool isMultiple = false}) {
    return showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(isMultiple ? "Remove Selected?" : "Cancel Appointment?"),
        content: const Text("This session will be marked as cancelled."),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Go Back"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: danger),
            child: const Text("Confirm", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        centerTitle: true,
        leading: _isSelectionMode
            ? IconButton(
                icon: const Icon(Icons.close, color: inkMuted),
                onPressed: () => setState(() {
                  _isSelectionMode = false;
                  selectedIds.clear();
                }),
              )
            : IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: primary,
                  size: 18,
                ),
                onPressed: () => Navigator.pop(context),
              ),
        title: Text(
          _isSelectionMode ? "${selectedIds.length} Selected" : "Appointments",
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold,
            color: inkDark,
          ),
        ),
        actions: [
          if (_isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all, color: primary),
              onPressed: () {
                List<Map<String, dynamic>> currentList =
                    _tabController.index == 0
                    ? upcomingAppointments
                    : previousAppointments;
                setState(() {
                  if (selectedIds.length == currentList.length) {
                    selectedIds.clear();
                  } else {
                    selectedIds = currentList
                        .map((e) => e['appointment_id'].toString())
                        .toSet();
                  }
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: danger),
              onPressed: selectedIds.isEmpty
                  ? null
                  : _deleteSelectedAppointments,
            ),
          ] else
            IconButton(
              icon: const Icon(Icons.delete_outline, color: primary),
              onPressed: () => setState(() => _isSelectionMode = true),
            ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: _buildTabBar(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: primary))
          : TabBarView(
              controller: _tabController,
              children: [
                _buildListView(
                  upcomingAppointments,
                  "No upcoming sessions",
                  true,
                ),
                _buildListView(previousAppointments, "No history found", false),
              ],
            ),
    );
  }

  Widget _buildTabBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 0, 22, 12),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: rule),
        ),
        child: TabBar(
          controller: _tabController,
          indicator: BoxDecoration(
            gradient: const LinearGradient(colors: [deep, primary]),
            borderRadius: BorderRadius.circular(10),
          ),
          indicatorSize: TabBarIndicatorSize.tab,
          dividerColor: Colors.transparent,
          labelColor: Colors.white,
          unselectedLabelColor: inkMuted,
          tabs: const [
            Tab(text: "Upcoming"),
            Tab(text: "Previous"),
          ],
        ),
      ),
    );
  }

  Widget _buildListView(
    List<Map<String, dynamic>> list,
    String emptyMsg,
    bool isUpcoming,
  ) {
    if (list.isEmpty) {
      return Center(
        child: Text(emptyMsg, style: const TextStyle(color: inkMuted)),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
      itemCount: list.length,
      itemBuilder: (context, index) {
        final appt = list[index];
        final id = appt['appointment_id'].toString();
        final psychologist = appt['psychologist'] ?? {};
        final bool isSelected = selectedIds.contains(id);
        // Inside _buildListView itemBuilder
        final int statusValue =
            int.tryParse(appt['appointment_status'].toString()) ?? 0;

        // Logic: Only show the cancelled overlay if it is currently in a cancelled state (2, 3, or 5)
        // Once you reschedule, the status becomes 0 (Pending), so this becomes false.
        final bool isSlotCancelled =
            statusValue == 2 || statusValue == 3 || statusValue == 5;

        // Constraint: Can only cancel if status is 0 (Pending)
        final bool canBeCancelled = statusValue == 0;

        DateTime date = DateTime.parse(appt['appointment_date']);

        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: GestureDetector(
            onTap: _isSelectionMode
                ? () => setState(
                    () => isSelected
                        ? selectedIds.remove(id)
                        : selectedIds.add(id),
                  )
                : null,
            child: Dismissible(
              key: Key("${isUpcoming ? 'up' : 'pre'}_$id"),
              // UPDATED: Swipe only works if NOT selection mode AND status is 0
              direction: (!_isSelectionMode && canBeCancelled)
                  ? DismissDirection.endToStart
                  : DismissDirection.none,
              confirmDismiss: (_) => _showDeleteConfirmation(),
              onDismissed: (_) => _cancelAppointment(id),
              background: _buildDeleteBackground(),
              child: _buildAppointmentCard(
                appt: appt,
                name: psychologist['psychologist_name'] ?? "Counselor",
                childName: appt['child_name'] ?? "Not Specified",
                qualification:
                    psychologist['psychologist_qualification'] ?? "Expert",
                dayNum: DateFormat('d').format(date),
                monthStr: DateFormat('MMM').format(date),
                time: appt['appointment_time'] ?? "00:00",
                status: statusValue,
                isOnline:
                    int.tryParse(appt['appointment_type'].toString()) == 1,
                tokenData: appt['token_number']?.toString() ?? "N/A",
                isDeleted: isSlotCancelled,
                showStatus: isUpcoming,
                isSelected: isSelected,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildAppointmentCard({
    required Map<String, dynamic> appt,
    required String name,
    required String childName,
    required String qualification,
    required String dayNum,
    required String monthStr,
    required String time,
    required int status,
    required bool isOnline,
    required String tokenData,
    required bool isDeleted,
    required bool showStatus,
    required bool isSelected,
  }) {
    final Color statusColor = status == 1
        ? const Color(0xFF3D9A6B)
        : const Color(0xFFD4820A);
    final Color statusBg = status == 1
        ? const Color(0xFFDFF5EC)
        : const Color(0xFFFFF3DC);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isSelected
              ? primary
              : (isDeleted ? danger.withOpacity(0.3) : rule),
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Stack(
        children: [
          Row(
            children: [
              if (_isSelectionMode)
                Container(
                  width: 40,
                  alignment: Alignment.center,
                  child: Icon(
                    isSelected
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    color: isSelected ? primary : rule,
                  ),
                ),
              _buildDateColumn(dayNum, monthStr, isDeleted),
              Expanded(
                child: _buildInfoColumn(
                  name,
                  childName,
                  qualification,
                  isOnline,
                  status,
                  statusBg,
                  statusColor,
                  time,
                  showStatus,
                ),
              ),
              _buildActionColumn(appt, tokenData, status, name),
            ],
          ),
          if (isDeleted)
            _buildDeletedOverlay(appt['appointment_id'].toString()),
        ],
      ),
    );
  }

  Widget _buildDateColumn(String day, String month, bool isDeleted) {
    return Container(
      width: 65,
      height: 110,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDeleted
              ? [Colors.grey, Colors.grey.shade400]
              : [deep, primary],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            day,
            style: GoogleFonts.playfairDisplay(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          Text(
            month.toUpperCase(),
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoColumn(
    String name,
    String childName,
    String qual,
    bool isOnline,
    int status,
    Color bg,
    Color textCol,
    String time,
    bool showStatus,
  ) {
    String statusText = status == 1
        ? "Accepted"
        : (status == 2 || status == 3 || status == 5 ? "Cancelled" : "Pending");
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            name,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: inkDark,
              fontSize: 14,
            ),
          ),
          Row(
            children: [
              const Icon(Icons.child_care, size: 12, color: primary),
              const SizedBox(width: 4),
              Text(
                "For: $childName",
                style: const TextStyle(
                  color: primary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Text(
            qual,
            style: const TextStyle(color: inkMuted, fontSize: 11),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              _badge(
                isOnline ? "Online" : "Offline",
                isOnline ? soft : const Color(0xFFDCEEF6),
                primary,
                isOnline ? Icons.videocam : Icons.place,
              ),
              if (showStatus)
                _badge(
                  statusText,
                  (status == 2 || status == 3 || status == 5)
                      ? danger.withOpacity(0.1)
                      : bg,
                  (status == 2 || status == 3 || status == 5)
                      ? danger
                      : textCol,
                  Icons.circle,
                  iconSize: 5,
                ),
              _badge(time, soft, primary, Icons.schedule),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionColumn(
    Map<String, dynamic> appt,
    String token,
    int status,
    String name,
  ) {
    final int payStatus = int.tryParse(appt['payment_status'].toString()) ?? 0;
    return Container(
      width: 75,
      height: 125,
      decoration: const BoxDecoration(
        border: Border(left: BorderSide(color: rule)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            token,
            style: GoogleFonts.playfairDisplay(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: primary,
            ),
          ),
          const SizedBox(height: 4),
          if (status == 1 && !_isSelectionMode) ...[
            if (payStatus == 0)
              IconButton(
                icon: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Color(0xFF3D9A6B),
                  size: 20,
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PaymentGatewayScreen(
                        id: int.parse(appt['appointment_id'].toString()),
                        amt: 500,
                      ),
                    ),
                  ).then((_) => fetchAppointments());
                },
              ),
            if (payStatus == 1)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  children: [
                    Icon(Icons.verified, color: Color(0xFF3D9A6B), size: 20),
                    Text(
                      "PAID",
                      style: TextStyle(
                        color: Color(0xFF3D9A6B),
                        fontSize: 9,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            IconButton(
              icon: const Icon(
                Icons.chat_bubble_outline,
                color: primary,
                size: 20,
              ),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatPage(
                    receiverId: appt['psychologist_id'].toString(),
                    receiverName: name,
                    receiverPhoto: appt['psychologist']?['psychologist_photo'],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDeletedOverlay(String apptId) {
    return Positioned.fill(
      child: Container(
        color: Colors.white.withOpacity(0.92),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.warning_amber_rounded, color: danger, size: 16),
                  SizedBox(width: 4),
                  Text(
                    "Session Cancelled",
                    style: TextStyle(
                      color: danger,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () =>
                        _cancelAppointment(apptId), // Simplified dismiss logic
                    child: const Text(
                      "Dismiss",
                      style: TextStyle(color: inkMuted, fontSize: 10),
                    ),
                  ),
                  const SizedBox(width: 10),
                  ElevatedButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PsychologistList(),
                      ),
                    ),
                    style: ElevatedButton.styleFrom(backgroundColor: primary),
                    child: const Text(
                      "Reschedule",
                      style: TextStyle(color: Colors.white, fontSize: 10),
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

  Widget _buildDeleteBackground() {
    return Container(
      alignment: Alignment.centerRight,
      padding: const EdgeInsets.only(right: 24),
      decoration: BoxDecoration(
        color: danger,
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Icon(Icons.cancel_outlined, color: Colors.white),
    );
  }

  Widget _badge(
    String txt,
    Color bg,
    Color tc,
    IconData ic, {
    double iconSize = 10,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(ic, size: iconSize, color: tc),
          const SizedBox(width: 2),
          Text(
            txt,
            style: TextStyle(
              color: tc,
              fontWeight: FontWeight.bold,
              fontSize: 9,
            ),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String m, Color c) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(m),
        backgroundColor: c,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
