import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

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

class AvailabledateTime extends StatefulWidget {
  final DateTime selectedDate;
  const AvailabledateTime({super.key, required this.selectedDate});

  @override
  State<AvailabledateTime> createState() => _AvailabledateTimeState();
}

class _AvailabledateTimeState extends State<AvailabledateTime>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _startTimeController = TextEditingController();
  final TextEditingController _endTimeController = TextEditingController();

  bool _isSubmitting = false;
  int _appointmentType = 0; // 0: Offline, 1: Online

  List<Map<String, dynamic>> _availabilities = [];

  late AnimationController _listAnimCtrl;

  @override
  void initState() {
    super.initState();
    _listAnimCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fetchAvailabilities();
  }

  @override
  void dispose() {
    _listAnimCtrl.dispose();
    _startTimeController.dispose();
    _endTimeController.dispose();
    super.dispose();
  }

  // ── Database Operations ────────────────────────────────────────────────────

  Future<void> _fetchAvailabilities() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final data = await supabase
          .from('tbl_availability')
          .select()
          .eq('psychologist_id', user.id)
          .eq(
            'available_date',
            DateFormat('yyyy-MM-dd').format(widget.selectedDate),
          )
          .order('start_time', ascending: true);
      setState(() {
        _availabilities = List<Map<String, dynamic>>.from(data);
      });
      _listAnimCtrl.forward(from: 0);
    } catch (e) {
      debugPrint("Error fetching: $e");
    }
  }

  bool _isTimeOverlapping(DateTime newStart, DateTime newEnd) {
    for (var slot in _availabilities) {
      final existingStart = DateFormat("HH:mm:ss").parse(slot['start_time']);
      final existingEnd = DateFormat("HH:mm:ss").parse(slot['end_time']);
      if (newStart.isBefore(existingEnd) && newEnd.isAfter(existingStart)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _submitAvailability() async {
    if (_startTimeController.text.isEmpty || _endTimeController.text.isEmpty) {
      _showSnackBar("Please set both start and end times", isError: true);
      return;
    }
    final formatter = DateFormat.jm();
    final start = formatter.parse(_startTimeController.text);
    final end = formatter.parse(_endTimeController.text);
    if (!end.isAfter(start)) {
      _showSnackBar("End time must be after start time", isError: true);
      return;
    }
    if (_isTimeOverlapping(start, end)) {
      _showSnackBar("This slot overlaps with an existing one", isError: true);
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final user = supabase.auth.currentUser;
      final newRecord = await supabase
          .from('tbl_availability')
          .insert({
            'psychologist_id': user?.id,
            'available_date': DateFormat(
              'yyyy-MM-dd',
            ).format(widget.selectedDate),
            'start_time': _formatToDbTime(_startTimeController.text),
            'end_time': _formatToDbTime(_endTimeController.text),
            'appointment_type': _appointmentType,
          })
          .select()
          .single();
      HapticFeedback.lightImpact();
      _startTimeController.clear();
      _endTimeController.clear();
      setState(() {
        _availabilities.add(newRecord);
        _availabilities.sort(
          (a, b) => a['start_time'].compareTo(b['start_time']),
        );
      });
      _showSnackBar("Slot added successfully");
    } catch (e) {
      _showSnackBar("Error: $e", isError: true);
    } finally {
      setState(() => _isSubmitting = false);
    }
  }

  Future<void> _processDeletion(
    dynamic availabilityId,
    Map<String, dynamic> removedItem,
    int index,
  ) async {
    try {
      // 1. Fetch the parent IDs of all appointments linked to this slot
      // before updating/nullifying the reference.
      final List<dynamic> affectedAppointments = await supabase
          .from('tbl_appointment')
          .select('parent_id')
          .eq('available_slot', availabilityId);

      // 2. Update appointment status to 'Cancelled' (3)
      await supabase
          .from('tbl_appointment')
          .update({'appointment_status': 3, 'available_slot': null})
          .eq('available_slot', availabilityId);

      // 3. Delete the actual availability slot
      await supabase
          .from('tbl_availability')
          .delete()
          .eq('availability_id', availabilityId);

      // 4. Send notifications to all affected parents
      if (affectedAppointments.isNotEmpty) {
        final List<Map<String, dynamic>>
        notifications = affectedAppointments.map((appt) {
          return {
            'parent_id': appt['parent_id'],
            'notification_title': 'Appointment Cancelled ⚠️',
            'notification_message':
                'Your scheduled appointment has been cancelled as the psychologist is no longer available at this time.',
            'is_read': false,
            'created_at': DateTime.now().toIso8601String(),
          };
        }).toList();

        // Bulk insert notifications
        await supabase.from('tbl_notification').insert(notifications);
      }

      HapticFeedback.mediumImpact();
    } catch (e) {
      debugPrint("Error deleting slot: $e");
      setState(() => _availabilities.insert(index, removedItem));
      _showSnackBar("Delete failed: $e", isError: true);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildInputForm(),
          // Section header for list
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
            child: Row(
              children: [
                Text(
                  "Available Slots",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _T.inkDark,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(width: 8),
                if (_availabilities.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _T.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      "${_availabilities.length}",
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: _T.primary,
                      ),
                    ),
                  ),
                const Spacer(),
                Text(
                  "Swipe left to delete",
                  style: TextStyle(fontSize: 11, color: _T.inkMuted),
                ),
              ],
            ),
          ),
          Expanded(child: _buildAvailabilityList()),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _T.background,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: _T.inkDark,
          size: 18,
        ),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            DateFormat('EEEE').format(widget.selectedDate),
            style: TextStyle(
              color: _T.inkDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          Text(
            DateFormat('MMMM d, yyyy').format(widget.selectedDate),
            style: TextStyle(
              color: _T.inkMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
      centerTitle: true,
    );
  }

  // ── Input Form ─────────────────────────────────────────────────────────────

  Widget _buildInputForm() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Form title
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _T.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.add_circle_outline_rounded,
                  color: _T.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                "Add New Slot",
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: _T.inkDark,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Time pickers row
          Row(
            children: [
              Expanded(
                child: _buildTimeField(
                  _startTimeController,
                  "Start Time",
                  Icons.play_circle_outline_rounded,
                  true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  color: _T.soft,
                  size: 20,
                ),
              ),
              Expanded(
                child: _buildTimeField(
                  _endTimeController,
                  "End Time",
                  Icons.stop_circle_outlined,
                  false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Type chips + Add button
          Row(
            children: [
              _buildTypeChip(0, "Offline", Icons.location_on_rounded),
              const SizedBox(width: 8),
              _buildTypeChip(1, "Online", Icons.videocam_rounded),
              const Spacer(),
              _buildAddButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTypeChip(int type, String label, IconData icon) {
    final selected = _appointmentType == type;
    final chipColor = type == 1
        ? const Color(0xFF00BFA5)
        : const Color(0xFFFF7043);

    return GestureDetector(
      onTap: () => setState(() => _appointmentType = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? chipColor.withOpacity(0.12) : _T.background,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? chipColor.withOpacity(0.4) : _T.rule,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: selected ? chipColor : _T.inkMuted),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? chipColor : _T.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddButton() {
    return GestureDetector(
      onTap: _isSubmitting ? null : _submitAvailability,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          gradient: _isSubmitting
              ? null
              : const LinearGradient(
                  colors: [_T.primary, _T.medium],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: _isSubmitting ? _T.soft : null,
          borderRadius: BorderRadius.circular(14),
          boxShadow: _isSubmitting
              ? []
              : [
                  BoxShadow(
                    color: _T.primary.withOpacity(0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: _isSubmitting
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _T.primary,
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.add_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    "Add Slot",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildTimeField(
    TextEditingController ctrl,
    String hint,
    IconData icon,
    bool isStart,
  ) {
    final hasValue = ctrl.text.isNotEmpty;
    return GestureDetector(
      onTap: () async {
        final picked = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
          builder: (context, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.light(
                primary: _T.primary,
                onPrimary: Colors.white,
                surface: _T.surface,
                onSurface: _T.inkDark,
              ),
            ),
            child: child!,
          ),
        );
        if (picked != null) {
          final now = DateTime.now();
          final dt = DateTime(
            now.year,
            now.month,
            now.day,
            picked.hour,
            picked.minute,
          );
          setState(() {
            ctrl.text = DateFormat.jm().format(dt);
            if (isStart && _endTimeController.text.isEmpty) {
              _endTimeController.text = DateFormat.jm().format(
                dt.add(const Duration(minutes: 60)),
              );
            }
          });
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: hasValue ? _T.primary.withOpacity(0.06) : _T.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: hasValue ? _T.primary.withOpacity(0.3) : _T.rule,
            width: hasValue ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: hasValue ? _T.primary : _T.inkMuted),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: hasValue ? _T.primary : _T.inkMuted,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ctrl.text.isNotEmpty ? ctrl.text : "Tap to set",
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: hasValue
                          ? _T.inkDark
                          : _T.inkMuted.withOpacity(0.6),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Availability List ──────────────────────────────────────────────────────

  Widget _buildAvailabilityList() {
    if (_availabilities.isEmpty) {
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
              child: Icon(
                Icons.calendar_today_outlined,
                size: 30,
                color: _T.soft,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              "No slots yet",
              style: TextStyle(
                color: _T.inkDark,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              "Add your first availability slot above",
              style: TextStyle(color: _T.inkMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      itemCount: _availabilities.length,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      itemBuilder: (context, index) {
        final item = _availabilities[index];
        final availabilityId =
            item['availability_id'] ?? item['available_slot'];
        final isOnline = item['appointment_type'] == 1;
        final typeColor = isOnline
            ? const Color(0xFF00BFA5)
            : const Color(0xFFFF7043);

        return Dismissible(
          key: ValueKey(availabilityId.toString()),
          direction: DismissDirection.endToStart,
          confirmDismiss: (_) => _confirmDeleteDialog(),
          onDismissed: (_) {
            final removedItem = _availabilities[index];
            setState(() => _availabilities.removeAt(index));
            _processDeletion(availabilityId, removedItem, index);
          },
          background: Container(
            margin: const EdgeInsets.only(bottom: 10),
            alignment: Alignment.centerRight,
            padding: const EdgeInsets.only(right: 22),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFEF5350), Color(0xFFE57373)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.white,
                  size: 22,
                ),
                const SizedBox(height: 2),
                const Text(
                  "Delete",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          child: Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _T.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _T.rule),
              boxShadow: [
                BoxShadow(
                  color: _T.soft.withOpacity(0.25),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                // Time icon block
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isOnline
                        ? Icons.videocam_rounded
                        : Icons.location_on_rounded,
                    color: typeColor,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                // Time info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "${_formatToDisplay(item['start_time'])} – ${_formatToDisplay(item['end_time'])}",
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: _T.inkDark,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.timelapse_rounded,
                            size: 11,
                            color: _T.inkMuted,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            _slotDuration(item['start_time'], item['end_time']),
                            style: TextStyle(color: _T.inkMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Session type badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: typeColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isOnline ? "Online" : "Offline",
                    style: TextStyle(
                      color: typeColor,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<bool?> _confirmDeleteDialog() {
    return showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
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
                "Delete Slot?",
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _T.inkDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                "This will remove the slot and cancel any linked appointments.",
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: _T.inkMuted, height: 1.5),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => Navigator.pop(context, false),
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
                      onTap: () => Navigator.pop(context, true),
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

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _formatToDisplay(String dbTime) {
    try {
      return DateFormat.jm().format(DateFormat("HH:mm:ss").parse(dbTime));
    } catch (_) {
      return dbTime;
    }
  }

  String _formatToDbTime(String time12h) {
    return DateFormat("HH:mm:ss").format(DateFormat.jm().parse(time12h));
  }

  String _slotDuration(String start, String end) {
    try {
      final s = DateFormat("HH:mm:ss").parse(start);
      final e = DateFormat("HH:mm:ss").parse(end);
      final diff = e.difference(s).inMinutes;
      if (diff >= 60) {
        final h = diff ~/ 60;
        final m = diff % 60;
        return m == 0 ? "${h}h" : "${h}h ${m}m";
      }
      return "${diff}m";
    } catch (_) {
      return "";
    }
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
