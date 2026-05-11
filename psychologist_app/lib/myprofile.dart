import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import 'package:psychologist_app/availabledate_time.dart';
import 'package:psychologist_app/myappointments.dart';
import 'package:psychologist_app/editavailability.dart';
import 'package:psychologist_app/settings.dart';
import 'package:psychologist_app/editprofile.dart';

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

class Myprofile extends StatefulWidget {
  const Myprofile({super.key});

  @override
  State<Myprofile> createState() => _MyprofileState();
}

class _MyprofileState extends State<Myprofile> with TickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  Map<String, dynamic>? psychData;
  Map<String, dynamic>? nextAppointment;
  bool _isLoading = true;

  int patientCount = 0;
  int onlineCount = 0;
  int offlineCount = 0;
  int monthlyIncome = 0;
  int lifetimeRevenue = 0;

  DateTime _selectedOverviewDate = DateTime.now();
  DateTime _activeSelectedDate = DateTime.now();
  List<DateTime> leaveDates = [];

  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    fetchInitialData();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> fetchInitialData() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      await Future.wait([
        fetchProfile(),
        fetchAnalytics(),
        fetchLeaves(),
        fetchUpcomingAppointment(),
        fetchLifetimeRevenue(),
      ]);
    } catch (e) {
      debugPrint("Initialization Error: $e");
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
        _fadeCtrl.forward(from: 0);
      }
    }
  }

  Future<void> fetchProfile() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final data = await supabase
          .from('tbl_psychologist')
          .select()
          .eq('psychologist_id', user.id)
          .maybeSingle();
      if (data != null) setState(() => psychData = data);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  Future<void> fetchUpcomingAppointment() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final data = await supabase
          .from('tbl_appointment')
          .select('*, tbl_parent(parent_name)')
          .eq('psychologist_id', user.id)
          .gte('appointment_date', DateTime.now().toIso8601String())
          .order('appointment_date', ascending: true)
          .limit(1)
          .maybeSingle();
      setState(() => nextAppointment = data);
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  // ── FIX: Corrected Analytics Logic ──────────────────────────────────────────
  Future<void> fetchAnalytics() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      // 1. Calculate the Selected Month's range for Workload (Counts)
      final firstDay = DateTime(
        _selectedOverviewDate.year,
        _selectedOverviewDate.month,
        1,
      );
      final lastDay = DateTime(
        _selectedOverviewDate.year,
        _selectedOverviewDate.month + 1,
        0,
        23,
        59,
        59,
      );

      final String startStr = DateFormat('yyyy-MM-dd').format(firstDay);
      final String endStr = DateFormat('yyyy-MM-dd').format(lastDay);

      // Fetch Workload (Scheduled appointments in the selected month)
      final workloadResponse = await supabase
          .from('tbl_appointment')
          .select('appointment_type')
          .eq('psychologist_id', user.id)
          .gte('appointment_date', startStr)
          .lte('appointment_date', endStr);

      final List workloadData = workloadResponse as List;
      int online = 0;
      int offline = 0;

      for (var item in workloadData) {
        final type = int.tryParse(item['appointment_type']?.toString() ?? '');
        if (type == 1)
          online++;
        else if (type == 0)
          offline++;
      }

      // 2. Fetch "Amount Got" (Income Received up to Today)
      // We ignore the month picker for this value as requested.
      final incomeResponse = await supabase
          .from('tbl_appointment')
          .select('payment_status')
          .eq('psychologist_id', user.id)
          .eq('payment_status', 1) // Only count Paid status
          .lte(
            'created_at',
            DateTime.now().toIso8601String(),
          ); // Up to current date/time

      final int totalReceived = (incomeResponse as List).length * 500;

      if (mounted) {
        setState(() {
          onlineCount = online;
          offlineCount = offline;
          patientCount = workloadData.length;
          monthlyIncome =
              totalReceived; // Now reflects total amount "got" up to today
        });
      }
    } catch (e) {
      debugPrint("Analytics Error: $e");
    }
  }

  Future<void> fetchLifetimeRevenue() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      // Select paid appointments for this psychologist
      final response = await supabase
          .from('tbl_appointment')
          .select('appointment_id')
          .eq('psychologist_id', user.id)
          .eq('payment_status', 1);

      final List data = response as List;
      if (mounted) {
        setState(() {
          lifetimeRevenue = data.length * 500;
        });
      }
    } catch (e) {
      debugPrint("Lifetime Revenue Error: $e");
    }
  }

  Future<void> fetchLeaves() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;
      final response = await supabase
          .from('tbl_leave')
          .select('leave_date')
          .eq('psychologist_id', user.id);
      final List data = response as List;
      setState(() {
        leaveDates = data
            .map((item) => DateTime.parse(item['leave_date']))
            .toList();
      });
    } catch (e) {
      debugPrint("Error: $e");
    }
  }

  void _showMonthYearPicker() {
    int tempMonth = _selectedOverviewDate.month;
    int tempYear = _selectedOverviewDate.year;

    showModalBottomSheet(
      context: context,
      backgroundColor: _T.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => Container(
        height: 320,
        padding: const EdgeInsets.only(top: 12),
        child: Column(
          children: [
            // handle bar
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _T.soft,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    style: TextButton.styleFrom(foregroundColor: _T.inkMuted),
                    child: const Text("Cancel"),
                  ),
                  Text(
                    "Select Period",
                    style: TextStyle(
                      color: _T.inkDark,
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      setState(
                        () => _selectedOverviewDate = DateTime(
                          tempYear,
                          tempMonth,
                        ),
                      );
                      fetchAnalytics();
                      Navigator.pop(context);
                    },
                    style: TextButton.styleFrom(foregroundColor: _T.primary),
                    child: const Text(
                      "Done",
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: _T.rule, height: 1),
            const SizedBox(height: 8),
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoPicker(
                      scrollController: FixedExtentScrollController(
                        initialItem: tempMonth - 1,
                      ),
                      itemExtent: 44,
                      selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                        background: _T.primary.withOpacity(0.08),
                      ),
                      onSelectedItemChanged: (i) => tempMonth = i + 1,
                      children: List.generate(
                        12,
                        (i) => Center(
                          child: Text(
                            DateFormat('MMMM').format(DateTime(2022, i + 1)),
                            style: TextStyle(color: _T.inkDark, fontSize: 15),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1, color: _T.rule),
                  Expanded(
                    child: CupertinoPicker(
                      scrollController: FixedExtentScrollController(
                        initialItem: tempYear - 2024,
                      ),
                      itemExtent: 44,
                      selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
                        background: _T.primary.withOpacity(0.08),
                      ),
                      onSelectedItemChanged: (i) => tempYear = 2024 + i,
                      children: List.generate(
                        7,
                        (i) => Center(
                          child: Text(
                            (2024 + i).toString(),
                            style: TextStyle(color: _T.inkDark, fontSize: 15),
                          ),
                        ),
                      ),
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

  // ── BUILD ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: _T.primary))
          : FadeTransition(
              opacity: _fadeAnim,
              child: RefreshIndicator(
                onRefresh: fetchInitialData,
                color: _T.primary,
                backgroundColor: _T.surface,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildProfileHero(),
                      const SizedBox(height: 20),
                      _buildEarningsCard(),
                      const SizedBox(height: 24),
                      _buildOverviewSection(),
                      const SizedBox(height: 28),
                      _buildAvailabilitySection(),
                      const SizedBox(height: 28),
                      _buildSessionsSection(),
                    ],
                  ),
                ),
              ),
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
      title: Text(
        "My Profile",
        style: TextStyle(
          color: _T.inkDark,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      centerTitle: true,
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          decoration: BoxDecoration(
            color: _T.soft.withOpacity(0.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: Icon(Icons.settings_outlined, color: _T.inkDark, size: 20),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Settings()),
            ),
          ),
        ),
      ],
    );
  }

  // ── Profile Hero ──────────────────────────────────────────────────────────────

  Widget _buildProfileHero() {
    final photoUrl = psychData?['psychologist_photo'] as String?;
    final name = psychData?['psychologist_name'] ?? "Name";
    final email = psychData?['psychologist_email'] ?? "Email";

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.4),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Avatar with ring
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [_T.medium, _T.primary],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: CircleAvatar(
              radius: 34,
              backgroundColor: _T.soft,
              backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                  ? NetworkImage(photoUrl)
                  : null,
              child: (photoUrl == null || photoUrl.isEmpty)
                  ? Icon(Icons.psychology_rounded, color: _T.primary, size: 28)
                  : null,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: _T.inkDark,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  email,
                  style: TextStyle(color: _T.inkMuted, fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                // Specialty chip
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _T.background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _T.rule),
                  ),
                  child: Text(
                    psychData?['psychologist_speciality'] ?? "Psychologist",
                    style: TextStyle(
                      fontSize: 11,
                      color: _T.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Edit button
          GestureDetector(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const Editprofile()),
            ).then((_) => fetchInitialData()),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _T.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: _T.rule),
              ),
              child: Icon(Icons.edit_outlined, color: _T.primary, size: 16),
            ),
          ),
        ],
      ),
    );
  }

  // ── Earnings Card ─────────────────────────────────────────────────────────────

  Widget _buildEarningsCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_T.deep, Color(0xFF4A2D8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: _T.deep.withOpacity(0.35),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Decorative circle
          Positioned(
            right: -18,
            top: -18,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.05),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        "Total Earnings",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "All time",
                      style: TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "₹ $monthlyIncome",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Monthly Income",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          "₹ $lifetimeRevenue",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Lifetime revenue",
                          style: TextStyle(
                            color: Colors.white.withOpacity(0.5),
                            fontSize: 12,
                          ),
                        ),
                      ],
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

  // ── Overview Section ──────────────────────────────────────────────────────────

  Widget _buildOverviewSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionLabel(
              "${DateFormat('MMMM yyyy').format(_selectedOverviewDate)} Overview",
            ),
            GestureDetector(
              onTap: _showMonthYearPicker,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: _T.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _T.primary.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Text(
                      "Change",
                      style: TextStyle(
                        color: _T.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.unfold_more_rounded,
                      color: _T.primary,
                      size: 14,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildAnalyticsGrid(),
      ],
    );
  }

  Widget _buildAnalyticsGrid() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatItem(
              "Patients",
              patientCount.toString(),
              Icons.people_alt_rounded,
              _T.primary,
            ),
          ),
          _buildStatDivider(),
          Expanded(
            child: _buildStatItem(
              "Online",
              onlineCount.toString(),
              Icons.videocam_rounded,
              const Color(0xFF00BFA5),
            ),
          ),
          _buildStatDivider(),
          Expanded(
            child: _buildStatItem(
              "Offline",
              offlineCount.toString(),
              Icons.location_on_rounded,
              const Color(0xFFFF7043),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(height: 10),
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _T.inkDark,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: _T.inkMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStatDivider() => Container(
    height: 48,
    width: 1,
    color: _T.rule,
    margin: const EdgeInsets.symmetric(horizontal: 4),
  );

  // ── Availability Section ──────────────────────────────────────────────────────

  Widget _buildAvailabilitySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [_sectionLabel("Availability")],
        ),
        const SizedBox(height: 14),
        _buildAvailabilityPicker(),
      ],
    );
  }

  Widget _buildAvailabilityPicker() {
    return SizedBox(
      height: 84,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: 14,
        itemBuilder: (context, index) {
          final date = DateTime.now().add(Duration(days: index));
          final isSelected = DateUtils.isSameDay(_activeSelectedDate, date);
          final isLeave = leaveDates.any((d) => DateUtils.isSameDay(d, date));
          final isToday = DateUtils.isSameDay(DateTime.now(), date);

          return GestureDetector(
            onTap: () {
              setState(() => _activeSelectedDate = date);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AvailabledateTime(selectedDate: date),
                ),
              ).then((_) => fetchInitialData());
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: 62,
              margin: const EdgeInsets.only(right: 10),
              decoration: BoxDecoration(
                gradient: isLeave
                    ? const LinearGradient(
                        colors: [Color(0xFFEF5350), Color(0xFFE57373)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    : isSelected
                    ? const LinearGradient(
                        colors: [_T.primary, _T.medium],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      )
                    : null,
                color: (!isSelected && !isLeave) ? _T.surface : null,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isLeave
                      ? Colors.transparent
                      : isSelected
                      ? Colors.transparent
                      : isToday
                      ? _T.primary.withOpacity(0.5)
                      : _T.rule,
                  width: isToday && !isSelected ? 1.5 : 1,
                ),
                boxShadow: isSelected
                    ? [
                        BoxShadow(
                          color: _T.primary.withOpacity(0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ]
                    : [],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    isLeave ? "OFF" : DateFormat('EEE').format(date),
                    style: TextStyle(
                      color: (isLeave || isSelected)
                          ? Colors.white
                          : _T.inkMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    date.day.toString(),
                    style: TextStyle(
                      color: (isLeave || isSelected)
                          ? Colors.white
                          : _T.inkDark,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                    ),
                  ),
                  if (isToday && !isSelected && !isLeave) ...[
                    const SizedBox(height: 3),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _T.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Sessions Section ──────────────────────────────────────────────────────────

  Widget _buildSessionsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionLabel("Next Session"),
            GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const Myappointments()),
              ),
              child: Row(
                children: [
                  Text(
                    "View all",
                    style: TextStyle(
                      color: _T.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: _T.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _buildUpcomingCard(),
      ],
    );
  }

  Widget _buildUpcomingCard() {
    if (nextAppointment == null) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: _T.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _T.rule),
        ),
        child: Column(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: _T.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.event_available_outlined,
                color: _T.soft,
                size: 24,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              "No upcoming sessions",
              style: TextStyle(
                color: _T.inkMuted,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      );
    }

    final appDate = DateTime.parse(nextAppointment!['appointment_date']);
    final parentName =
        nextAppointment!['tbl_parent']?['parent_name'] ?? "Patient";
    final isOnline = nextAppointment!['appointment_type'].toString() == "1";
    final typeColor = isOnline
        ? const Color(0xFF00BFA5)
        : const Color(0xFFFF7043);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.4),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Icon block
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: typeColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              isOnline ? Icons.videocam_rounded : Icons.location_on_rounded,
              color: typeColor,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  parentName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: _T.inkDark,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      color: _T.inkMuted,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('MMM dd').format(appDate),
                      style: TextStyle(color: _T.inkMuted, fontSize: 12),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.access_time_rounded,
                      color: _T.inkMuted,
                      size: 12,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      DateFormat('hh:mm a').format(appDate),
                      style: TextStyle(color: _T.inkMuted, fontSize: 12),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Type badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────

  Widget _sectionLabel(String text) => Text(
    text,
    style: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w800,
      color: _T.inkDark,
      letterSpacing: -0.3,
    ),
  );
}
