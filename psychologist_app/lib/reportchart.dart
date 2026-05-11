import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class ReportChart extends StatefulWidget {
  const ReportChart({super.key});

  @override
  State<ReportChart> createState() => _ReportChartState();
}

class _ReportChartState extends State<ReportChart>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  bool _isLoading = true;
  List<FlSpot> _chartPoints = [];
  DateTime _selectedDate = DateTime.now();
  int _totalPatients = 0;
  int _peakDay = 0;
  int _peakCount = 0;

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  // ── Palette ────────────────────────────────────────────────────────────────
  static const Color _bg = Color(0xFF0F0F14);
  static const Color _surface = Color(0xFF1A1A24);
  static const Color _accent = Color(0xFF7B6EF6);
  static const Color _accentSoft = Color(0xFF9D93F8);
  static const Color _textPrimary = Color(0xFFF0EFF8);
  static const Color _textMuted = Color(0xFF6B6880);
  static const Color _cardBorder = Color(0xFF2A2A38);

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    fetchMonthlyData();
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  Future<void> fetchMonthlyData() async {
    setState(() => _isLoading = true);
    _animController.reset();
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final firstDay = DateTime(_selectedDate.year, _selectedDate.month, 1);
      final lastDay = DateTime(_selectedDate.year, _selectedDate.month + 1, 0);

      final response = await supabase
          .from('tbl_appointment')
          .select('appointment_date')
          .eq('psychologist_id', user.id)
          .gte('appointment_date', DateFormat('yyyy-MM-dd').format(firstDay))
          .lte('appointment_date', DateFormat('yyyy-MM-dd').format(lastDay));

      final List data = response as List;

      Map<int, int> countsByDay = {};
      for (var record in data) {
        DateTime date = DateTime.parse(record['appointment_date']);
        countsByDay[date.day] = (countsByDay[date.day] ?? 0) + 1;
      }

      int total = 0;
      int peak = 0;
      int peakDay = 0;
      List<FlSpot> points = [];

      for (int i = 1; i <= lastDay.day; i++) {
        final count = countsByDay[i] ?? 0;
        total += count;
        if (count > peak) {
          peak = count;
          peakDay = i;
        }
        points.add(FlSpot(i.toDouble(), count.toDouble()));
      }

      setState(() {
        _chartPoints = points;
        _totalPatients = total;
        _peakDay = peakDay;
        _peakCount = peak;
      });
      _animController.forward();
    } catch (e) {
      debugPrint("Supabase Error: $e");
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showScrollPicker() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => SizedBox(
        height: 320,
        child: Column(
          children: [
            // Handle bar
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: _textMuted,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      "Cancel",
                      style: TextStyle(color: _textMuted, fontSize: 15),
                    ),
                  ),
                  Text(
                    "Select Month",
                    style: TextStyle(
                      color: _textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      fetchMonthlyData();
                      Navigator.pop(context);
                    },
                    child: Text(
                      "Done",
                      style: TextStyle(color: _accentSoft, fontSize: 15),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CupertinoTheme(
                data: const CupertinoThemeData(
                  brightness: Brightness.dark,
                  textTheme: CupertinoTextThemeData(
                    dateTimePickerTextStyle: TextStyle(
                      color: _textPrimary,
                      fontSize: 18,
                    ),
                  ),
                ),
                child: CupertinoDatePicker(
                  mode: CupertinoDatePickerMode.monthYear,
                  initialDateTime: _selectedDate,
                  onDateTimeChanged: (date) =>
                      setState(() => _selectedDate = date),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(),
              const SizedBox(height: 24),
              _buildStatCards(),
              const SizedBox(height: 28),
              _buildChartLabel(),
              const SizedBox(height: 12),
              Expanded(child: _buildChartCard()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Growth Report",
              style: TextStyle(
                color: _textPrimary,
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: _showScrollPicker,
              child: Row(
                children: [
                  Text(
                    DateFormat('MMMM yyyy').format(_selectedDate),
                    style: TextStyle(
                      color: _accentSoft,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.unfold_more_rounded, color: _accentSoft, size: 16),
                ],
              ),
            ),
          ],
        ),
        // Refresh / reload icon
        GestureDetector(
          onTap: fetchMonthlyData,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _cardBorder),
            ),
            child: Icon(Icons.refresh_rounded, color: _textMuted, size: 20),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCards() {
    return Row(
      children: [
        _statCard(
          "Total",
          _totalPatients.toString(),
          "patients this month",
          Icons.people_alt_rounded,
        ),
        const SizedBox(width: 12),
        _statCard(
          "Peak Day",
          "Day $_peakDay",
          "$_peakCount patients",
          Icons.trending_up_rounded,
        ),
      ],
    );
  }

  Widget _statCard(String title, String value, String sub, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: _cardBorder),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: _accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: _accentSoft, size: 18),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(color: _textMuted, fontSize: 11),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: TextStyle(
                      color: _textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(sub, style: TextStyle(color: _textMuted, fontSize: 10)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartLabel() {
    return Row(
      children: [
        Container(
          width: 3,
          height: 18,
          decoration: BoxDecoration(
            color: _accent,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          "Daily appointments",
          style: TextStyle(
            color: _textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildChartCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 20, 16, 12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: _accent.withOpacity(0.08),
            blurRadius: 30,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: _isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: _accentSoft,
                strokeWidth: 2,
              ),
            )
          : FadeTransition(opacity: _fadeAnim, child: _buildChart()),
    );
  }

  Widget _buildChart() {
    final maxY =
        (_chartPoints.isEmpty
                ? 10.0
                : _chartPoints.map((s) => s.y).reduce((a, b) => a > b ? a : b) +
                      2)
            .ceilToDouble();

    return LineChart(
      LineChartData(
        // ── Touch tooltip ─────────────────────────────────────────────────
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (_) => const Color(0xFF2D2B40),
            tooltipMargin: 10,
            tooltipPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 8,
            ),
            getTooltipItems: (spots) => spots
                .map(
                  (s) => LineTooltipItem(
                    "${s.y.toInt()} patient${s.y != 1 ? 's' : ''}\nDay ${s.x.toInt()}",
                    const TextStyle(
                      color: _textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.5,
                    ),
                  ),
                )
                .toList(),
          ),
        ),

        // ── Grid ──────────────────────────────────────────────────────────
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (v) =>
              FlLine(color: _cardBorder, strokeWidth: 1, dashArray: [4, 4]),
        ),

        // ── Axis titles ───────────────────────────────────────────────────
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          bottomTitles: AxisTitles(
            axisNameWidget: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                "days",
                style: TextStyle(color: _textMuted, fontSize: 11),
              ),
            ),
            axisNameSize: 22,
            sideTitles: SideTitles(
              showTitles: true,
              interval: 5,
              reservedSize: 24,
              getTitlesWidget: (val, _) => Text(
                val.toInt().toString(),
                style: TextStyle(color: _textMuted, fontSize: 10),
              ),
            ),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              interval: maxY <= 6 ? 1 : (maxY / 4).ceilToDouble(),
              getTitlesWidget: (v, _) => Text(
                v.toInt().toString(),
                style: TextStyle(color: _textMuted, fontSize: 10),
              ),
            ),
          ),
        ),

        // ── Border ────────────────────────────────────────────────────────
        borderData: FlBorderData(show: false),

        // ── Chart line + gradient fill ────────────────────────────────────
        lineBarsData: [
          LineChartBarData(
            spots: _chartPoints,
            isCurved: true,
            curveSmoothness: 0.35,
            color: _accent,
            barWidth: 2.5,
            dotData: FlDotData(
              show: true,
              checkToShowDot: (spot, _) => spot.y > 0,
              getDotPainter: (spot, _, __, ___) => FlDotCirclePainter(
                radius: 3.5,
                color: _accentSoft,
                strokeColor: _surface,
                strokeWidth: 2,
              ),
            ),
            belowBarData: BarAreaData(
              show: true,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_accent.withOpacity(0.28), _accent.withOpacity(0.0)],
              ),
            ),
          ),
        ],

        minX: 1,
        minY: 0,
        maxY: maxY,
      ),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeInOut,
    );
  }
}
