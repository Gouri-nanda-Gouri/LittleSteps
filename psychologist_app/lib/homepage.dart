import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:psychologist_app/myappointments.dart';
import 'package:psychologist_app/myprofile.dart';
import 'package:psychologist_app/notification.dart';
import 'package:psychologist_app/reportchart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'chat_list.dart';
import 'parentlist.dart';

class Homepage extends StatefulWidget {
  const Homepage({super.key});

  @override
  State<Homepage> createState() => _HomepageState();
}

class _HomepageState extends State<Homepage>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  Map<String, dynamic>? psychData;
  List<Map<String, dynamic>> todayAppointments = [];

  Set<String> _leaveDates = {};
  Set<String> _appointmentDates = {};

  bool _isLoading = true;
  bool _isAppointmentsLoading = false;
  bool _isLeaveDay = false;

  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  static const Color deep = Color(0xFF2D1B5E);
  static const Color primary = Color(0xFF7B5EA7);
  static const Color medium = Color(0xFFA688D4);
  static const Color soft = Color(0xFFD4C4EE);
  static const Color background = Color(0xFFF0EBF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF2D1B5E);
  static const Color inkMuted = Color(0xFF7B6A9A);
  static const Color rule = Color(0xFFE6DDF5);
  static const Color danger = Color(0xFF9B3A5A);
  static const Color success = Color(0xFF3D9A6B);

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _initialFetch();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> _initialFetch() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _fetchAllLeaveDates(),
      _fetchAllAppointmentDates(),
      _fetchDashboardData(),
    ]);
    setState(() => _isLoading = false);
    _animController.forward(from: 0);
  }

  Future<void> _fetchAllLeaveDates() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final List<dynamic> data = await supabase
          .from('tbl_leave')
          .select('leave_date')
          .eq('psychologist_id', user.id)
          .eq('leave_status', '1');
      setState(() {
        _leaveDates = data.map((d) => d['leave_date'].toString()).toSet();
      });
    } catch (e) {
      debugPrint("Leave Fetch Error: $e");
    }
  }

  Future<void> _fetchAllAppointmentDates() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final List<dynamic> data = await supabase
          .from('tbl_appointment')
          .select('appointment_date')
          .eq('psychologist_id', user.id);
      setState(() {
        _appointmentDates = data
            .map((d) => d['appointment_date'].toString())
            .toSet();
      });
    } catch (e) {
      debugPrint("Appointment Marker Fetch Error: $e");
    }
  }

  Future<void> _fetchDashboardData() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final String targetDate = DateFormat('yyyy-MM-dd').format(_selectedDay!);
      if (psychData == null) {
        psychData = await supabase
            .from('tbl_psychologist')
            .select()
            .eq('psychologist_id', user.id)
            .single();
      }
      final List<dynamic> appointments = await supabase
          .from('tbl_appointment')
          .select('*, tbl_parent(parent_name, parent_photo)')
          .eq('psychologist_id', user.id)
          .eq('appointment_date', targetDate)
          .order('appointment_time', ascending: true);
      if (mounted) {
        setState(() {
          _isLeaveDay = _leaveDates.contains(targetDate);
          todayAppointments = List<Map<String, dynamic>>.from(appointments);
          _isAppointmentsLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Data Fetch Error: $e");
      if (mounted) setState(() => _isAppointmentsLoading = false);
    }
  }

  Future<void> _toggleLeave() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (_selectedDay!.isBefore(today)) {
      _showSnackBar("Cannot modify leave for past dates", isError: true);
      return;
    }
    final user = supabase.auth.currentUser;
    if (user == null) return;
    final String leaveDate = DateFormat('yyyy-MM-dd').format(_selectedDay!);
    try {
      if (_isLeaveDay) {
        await supabase
            .from('tbl_leave')
            .delete()
            .eq('psychologist_id', user.id)
            .eq('leave_date', leaveDate);
        setState(() => _leaveDates.remove(leaveDate));
        _showSnackBar("Leave cancelled");
      } else {
        await supabase.from('tbl_leave').upsert({
          'psychologist_id': user.id,
          'leave_date': leaveDate,
          'leave_status': '1',
        });
        setState(() => _leaveDates.add(leaveDate));
        _showSnackBar("Leave marked successfully");
      }
      _fetchDashboardData();
    } catch (e) {
      debugPrint("Toggle Error: $e");
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: isError ? danger : primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return "morning";
    if (hour < 17) return "afternoon";
    return "evening";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: primary, strokeWidth: 2),
            )
          : SafeArea(
              child: FadeTransition(
                opacity: _fadeAnim,
                child: RefreshIndicator(
                  onRefresh: _initialFetch,
                  color: primary,
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 20),
                        _buildTopBar(),
                        const SizedBox(height: 24),
                        _buildHeroBanner(),
                        const SizedBox(height: 28),
                        _buildSectionRule("CALENDAR"),
                        const SizedBox(height: 14),
                        _buildCalendarCard(),
                        const SizedBox(height: 28),
                        _buildSectionRule("QUICK ACTIONS"),
                        const SizedBox(height: 14),
                        _buildQuickActions(),
                        const SizedBox(height: 28),
                        _buildSectionRule(
                          "SCHEDULE · ${DateFormat('dd MMM').format(_selectedDay!).toUpperCase()}",
                        ),
                        const SizedBox(height: 14),
                        _isAppointmentsLoading
                            ? const Center(
                                child: CircularProgressIndicator(
                                  color: primary,
                                  strokeWidth: 2,
                                ),
                              )
                            : _buildAppointmentList(),
                        const SizedBox(height: 40),
                      ],
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  Widget _buildTopBar() {
    final name = psychData?['psychologist_name']?.split(' ')[0] ?? 'Doctor';
    final photo = psychData?['psychologist_photo'];
    final initials = (psychData?['psychologist_name'] ?? 'D')
        .toString()
        .trim()
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Good ${_greeting()},",
              style: const TextStyle(
                fontSize: 13,
                color: inkMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),

            Text(
              "Dr. $name",
              style: GoogleFonts.playfairDisplay(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: inkDark,
                height: 1.1,
              ),
            ),
          ],
        ),
        Row(
          children: [
            IconButton(
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PsychologistNotificationPage(),
                  ),
                );
              },
              icon: const Icon(
                Icons.notifications,
                color: Color.fromARGB(255, 0, 0, 0),
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const Myprofile()),
              ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [medium, primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: primary.withOpacity(0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 24,
                  backgroundColor: soft,
                  backgroundImage: photo != null ? NetworkImage(photo) : null,
                  child: photo == null
                      ? Text(
                          initials,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: primary,
                          ),
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHeroBanner() {
    final total = todayAppointments.length;
    final dateStr = DateFormat('EEEE, MMM d').format(DateTime.now());
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [deep, primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.3),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.06),
              ),
            ),
          ),
          Positioned(
            right: 20,
            bottom: -30,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.04),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  dateStr,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withOpacity(0.9),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "$total",
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          height: 1,
                        ),
                      ),
                      Text(
                        total == 1 ? "appointment today" : "appointments today",
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.white.withOpacity(0.75),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.calendar_month_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionRule(String label) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: inkMuted,
            letterSpacing: 2.5,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Divider(color: rule, thickness: 1)),
      ],
    );
  }

  Widget _buildCalendarCard() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: rule),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Column(
        children: [
          TableCalendar(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            calendarFormat: CalendarFormat.month,
            headerStyle: HeaderStyle(
              formatButtonVisible: false,
              titleCentered: true,
              titleTextStyle: GoogleFonts.playfairDisplay(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: inkDark,
              ),
              leftChevronIcon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.chevron_left_rounded,
                  color: primary,
                  size: 18,
                ),
              ),
              rightChevronIcon: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.chevron_right_rounded,
                  color: primary,
                  size: 18,
                ),
              ),
            ),
            daysOfWeekStyle: const DaysOfWeekStyle(
              weekdayStyle: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: inkMuted,
              ),
              weekendStyle: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: primary,
              ),
            ),
            calendarBuilders: CalendarBuilders(
              prioritizedBuilder: (context, day, focusedDay) {
                final dateKey = DateFormat('yyyy-MM-dd').format(day);
                final isSelected = isSameDay(_selectedDay, day);
                final isLeave = _leaveDates.contains(dateKey);
                final hasAppointment = _appointmentDates.contains(dateKey);
                final isPast = day.isBefore(today);
                final isToday = isSameDay(day, today);
                Color? bgColor;
                Color textColor = isPast ? inkMuted.withOpacity(0.4) : inkDark;
                bool hasGradient = false;
                if (hasAppointment) {
                  bgColor = success;
                  textColor = Colors.white;
                } else if (isLeave) {
                  bgColor = danger;
                  textColor = Colors.white;
                } else if (isSelected) {
                  hasGradient = true;
                  textColor = Colors.white;
                } else if (isToday) {
                  bgColor = soft;
                  textColor = primary;
                }
                return Opacity(
                  opacity: isPast ? 0.55 : 1.0,
                  child: Container(
                    margin: const EdgeInsets.all(5),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: hasGradient
                          ? const LinearGradient(
                              colors: [deep, primary],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: hasGradient ? null : bgColor,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 13,
                        color: textColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                );
              },
            ),
            onDaySelected: (selectedDay, focusedDay) {
              setState(() {
                _selectedDay = selectedDay;
                _focusedDay = focusedDay;
                _isAppointmentsLoading = true;
              });
              _fetchDashboardData();
            },
          ),
          const Divider(color: rule, height: 1),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legendDot(success, "Appointment"),
                const SizedBox(width: 16),
                _legendDot(danger, "Leave"),
                const SizedBox(width: 16),
                _legendDot(soft, "Today", textColor: primary),
              ],
            ),
          ),
          const SizedBox(height: 6),
          if (!_selectedDay!.isBefore(today))
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: GestureDetector(
                onTap: _toggleLeave,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: _isLeaveDay
                        ? const Color(0xFFDFF5EC)
                        : const Color(0xFFFDE8EE),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: _isLeaveDay
                          ? success.withOpacity(0.4)
                          : danger.withOpacity(0.4),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        _isLeaveDay
                            ? Icons.check_circle_outline_rounded
                            : Icons.event_busy_rounded,
                        color: _isLeaveDay ? success : danger,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        _isLeaveDay ? "Cancel Leave" : "Mark as Leave",
                        style: TextStyle(
                          color: _isLeaveDay ? success : danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 12,
                    color: inkMuted.withOpacity(0.5),
                  ),
                  const SizedBox(width: 5),
                  Text(
                    "Past dates cannot be modified",
                    style: TextStyle(
                      color: inkMuted.withOpacity(0.5),
                      fontSize: 12,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _legendDot(Color color, String label, {Color? textColor}) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            color: textColor ?? inkMuted,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      _ActionItem(
        icon: Icons.people_outline_rounded,
        label: "Patients",
        gradient: [const Color(0xFF5B8FA8), const Color(0xFF3A7CA5)],
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const Parentlist()),
        ),
      ),
      _ActionItem(
        icon: Icons.chat_bubble_outline_rounded,
        label: "Messages",
        gradient: [const Color(0xFFD4820A), const Color(0xFFB86E00)],
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ChatList()),
        ),
      ),
      _ActionItem(
        icon: Icons.insert_chart_outlined_rounded,
        label: "Reports",
        gradient: [success, const Color(0xFF2D7A57)],
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ReportChart()),
        ),
      ),
      _ActionItem(
        icon: Icons.videocam_outlined,
        label: "Sessions",
        gradient: [primary, deep],
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const Myappointments()),
        ),
      ),
    ];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: actions
          .map(
            (a) => GestureDetector(
              onTap: a.onTap,
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: a.gradient,
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: a.gradient[0].withOpacity(0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Icon(a.icon, color: Colors.white, size: 24),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    a.label,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: inkDark,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildAppointmentList() {
    if (todayAppointments.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 36),
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: rule),
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: soft.withOpacity(0.4),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.event_available_outlined,
                size: 30,
                color: primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              "No appointments",
              style: TextStyle(
                color: inkMuted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 3),
            const Text(
              "Free day — enjoy the break!",
              style: TextStyle(color: inkMuted, fontSize: 12),
            ),
          ],
        ),
      );
    }
    return Column(
      children: todayAppointments.map((appt) {
        final parentName = appt['tbl_parent']?['parent_name'] ?? "Parent";
        final parentPhoto = appt['tbl_parent']?['parent_photo'];
        final initials = parentName.toString().trim().isNotEmpty
            ? parentName.toString().trim()[0].toUpperCase()
            : "P";
        final time = appt['appointment_time'] ?? "—";
        final int typeValue =
            int.tryParse(appt['appointment_type']?.toString() ?? '0') ?? 0;
        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: rule),
            boxShadow: [
              BoxShadow(
                color: primary.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [deep, primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.schedule_rounded,
                      color: Colors.white,
                      size: 13,
                    ),
                    Text(
                      time.length > 5 ? time.substring(0, 5) : time,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [medium, primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: parentPhoto != null
                    ? ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(parentPhoto, fit: BoxFit.cover),
                      )
                    : Center(
                        child: Text(
                          initials,
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: surface,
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
                      parentName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: inkDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: typeValue == 1 ? soft : const Color(0xFFDCEEF6),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        typeValue == 1 ? "Online" : "Offline",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: typeValue == 1
                              ? primary
                              : const Color(0xFF3A7CA5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: inkMuted,
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _ActionItem {
  final IconData icon;
  final String label;
  final List<Color> gradient;
  final VoidCallback onTap;
  const _ActionItem({
    required this.icon,
    required this.label,
    required this.gradient,
    required this.onTap,
  });
}
