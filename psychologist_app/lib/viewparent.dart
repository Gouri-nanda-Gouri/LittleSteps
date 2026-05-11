import 'package:flutter/material.dart';
import 'package:psychologist_app/childprofile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

// ── Palette ────────────────────────────────────────────────────────────────
class _P {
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

class Viewparent extends StatefulWidget {
  final Map<String, dynamic> parentData;
  final String appointmentId;

  const Viewparent({
    super.key,
    required this.parentData,
    required this.appointmentId,
  });

  @override
  State<Viewparent> createState() => _ViewparentState();
}

class _ViewparentState extends State<Viewparent> {
  final SupabaseClient supabase = Supabase.instance.client;

  Map<String, dynamic>? child;
  List<dynamic> pastAppointments = [];

  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
  }

  Future<void> _fetchDetails() async {
    try {
      final parentId = widget.parentData['parent_id'].toString();

      final results = await Future.wait([
        supabase
            .from('tbl_appointment')
            .select('*, fk_tbl_child:tbl_child(*)')
            .eq('appointment_id', widget.appointmentId)
            .maybeSingle(),
        supabase
            .from('tbl_appointment')
            .select('appointment_date, appointment_time')
            .eq('parent_id', parentId)
            .eq('appointment_status', '1')
            .lt('appointment_date', DateTime.now().toIso8601String())
            .order('appointment_date', ascending: false),
      ]);

      if (mounted) {
        setState(() {
          child = results[0] as Map<String, dynamic>?;
          pastAppointments = results[1] as List<dynamic>;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Fetch Error: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendNotification(String status) async {
    try {
      final parentId = widget.parentData['parent_id'];
      final title = status == '1' ? "Booking Accepted! 🎉" : "Booking Update";
      final message = status == '1'
          ? "Your appointment has been accepted by the psychologist."
          : "Your appointment has been rejected by the psychologist.";

      await supabase.from('tbl_notification').insert({
        'parent_id': parentId,
        'notification_title': title,
        'notification_message': message,
        'is_read': false,
        'created_at': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      debugPrint("Notification error: $e");
    }
  }

  Future<void> _updateStatus(String status) async {
    setState(() => _isUpdating = true);
    try {
      await supabase
          .from('tbl_appointment')
          .update({'appointment_status': status})
          .eq('appointment_id', widget.appointmentId);
      await _sendNotification(status);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: status == '1'
                ? const Color(0xFF3A7D5B)
                : const Color(0xFFB94040),
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            content: Row(
              children: [
                Icon(
                  status == '1'
                      ? Icons.check_circle_outline
                      : Icons.cancel_outlined,
                  color: Colors.white,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Text(
                  status == '1'
                      ? "Appointment Accepted"
                      : "Appointment Declined",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      debugPrint("Update error: $e");
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _P.deep,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _P.medium))
          : Stack(
              children: [
                // ── Dark top region ──
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 300,
                  child: Container(color: _P.deep),
                ),
                // ── Light body region ──
                Positioned(
                  top: 260,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    decoration: const BoxDecoration(
                      color: _P.background,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(32),
                      ),
                    ),
                  ),
                ),
                // ── Scrollable content ──
                SafeArea(
                  child: RefreshIndicator(
                    color: _P.primary,
                    onRefresh: _fetchDetails,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverToBoxAdapter(child: _buildTopBar()),
                        SliverToBoxAdapter(child: _buildAvatarSection()),
                        SliverToBoxAdapter(
                          child: Container(
                            decoration: const BoxDecoration(
                              color: _P.background,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                            ),
                            padding: const EdgeInsets.fromLTRB(20, 28, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _buildContactPills(),
                                const SizedBox(height: 28),
                                _buildLabel("Appointment For"),
                                const SizedBox(height: 12),
                                _buildTargetChildCard(),
                                const SizedBox(height: 28),
                                _buildLabel("Visit History"),
                                const SizedBox(height: 12),
                                _buildPastAppointments(),
                                const SizedBox(height: 120),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // ── Bottom action sheet ──
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: _buildActionButtons(),
                ),
              ],
            ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          _DarkIconButton(
            icon: Icons.arrow_back_ios_new_rounded,
            onTap: () => Navigator.pop(context),
          ),
          const Spacer(),
          const Text(
            "Profile",
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
          const Spacer(),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _buildAvatarSection() {
    final photo = widget.parentData['parent_photo'];
    final name = widget.parentData['parent_name'] ?? "Parent";

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _P.primary.withOpacity(0.35),
                    width: 2,
                  ),
                ),
              ),
              Container(
                width: 92,
                height: 92,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _P.soft, width: 2.5),
                ),
              ),
              CircleAvatar(
                radius: 40,
                backgroundColor: _P.medium,
                backgroundImage:
                    (photo != null && photo.toString().startsWith('http'))
                    ? NetworkImage(photo)
                    : null,
                child: photo == null
                    ? const Icon(
                        Icons.person_rounded,
                        size: 36,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
            decoration: BoxDecoration(
              color: const Color.fromARGB(255, 95, 70, 133).withOpacity(0.35),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color.fromARGB(
                  255,
                  191,
                  148,
                  254,
                ).withOpacity(0.4),
              ),
            ),
            child: const Text(
              "Parent · Registered",
              style: TextStyle(
                color: Color.fromARGB(255, 37, 19, 44),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildContactPills() {
    final email = widget.parentData['parent_email'] ?? "N/A";
    final contact = widget.parentData['parent_contact'] ?? "N/A";

    return Column(
      children: [
        _ContactPill(icon: Icons.email_rounded, label: "Email", value: email),
        const SizedBox(height: 10),
        _ContactPill(icon: Icons.phone_rounded, label: "Phone", value: contact),
      ],
    );
  }

  Widget _buildLabel(String text) {
    return Row(
      children: [
        Container(
          width: 3,
          height: 16,
          decoration: BoxDecoration(
            color: _P.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(
            color: _P.inkDark,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.1,
          ),
        ),
      ],
    );
  }

  Widget _buildTargetChildCard() {
    if (child == null) {
      return _ErrorBanner(message: "Could not load appointment details.");
    }

    final name = child!['child_name'] ?? "Unknown Child";
    final notes = child!['appointment_notes'] ?? "No notes provided";

    return GestureDetector(
      onTap: () {
        final rawId = child!['child_id'];
        final parsed = int.tryParse(rawId?.toString() ?? '') ?? 0;
        if (parsed != 0) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => Childprofile(
                childId: parsed,
                childName: child?['child_name'] ?? "Unknown",
              ),
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Error: Child ID missing")),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: _P.surface,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: _P.deep.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            // Left accent strip
            Container(
              width: 5,
              height: 80,
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [_P.primary, _P.medium],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.horizontal(
                  left: Radius.circular(20),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: _P.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.child_care_rounded,
                color: _P.primary,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: _P.inkDark,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    notes,
                    style: const TextStyle(color: _P.inkMuted, fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: _P.background,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 12,
                  color: _P.inkMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPastAppointments() {
    if (pastAppointments.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _P.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Row(
          children: [
            Icon(Icons.inbox_rounded, color: _P.soft, size: 20),
            SizedBox(width: 10),
            Text(
              "No previous appointments found.",
              style: TextStyle(color: _P.inkMuted, fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: _P.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _P.deep.withOpacity(0.07),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 4),
        itemCount: pastAppointments.length,
        separatorBuilder: (_, __) =>
            Divider(height: 1, indent: 68, endIndent: 16, color: _P.rule),
        itemBuilder: (_, i) {
          final appt = pastAppointments[i];
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _P.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text(
                      "${i + 1}",
                      style: const TextStyle(
                        color: _P.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    appt['appointment_date'].toString(),
                    style: const TextStyle(
                      color: _P.inkDark,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _P.soft.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    appt['appointment_time'].toString(),
                    style: const TextStyle(
                      color: _P.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildActionButtons() {
    if (_isLoading || child == null) return const SizedBox.shrink();

    final currentStatus = child!['appointment_status']?.toString() ?? '0';

    if (currentStatus != '0') {
      final accepted = currentStatus == '1';
      return Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        decoration: BoxDecoration(
          color: _P.surface,
          border: Border(top: BorderSide(color: _P.rule)),
          boxShadow: [
            BoxShadow(
              color: _P.deep.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
            decoration: BoxDecoration(
              color: accepted
                  ? const Color(0xFFEAF6EF)
                  : const Color(0xFFFCECEC),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  accepted ? Icons.check_circle_rounded : Icons.cancel_rounded,
                  color: accepted
                      ? const Color(0xFF3A7D5B)
                      : const Color(0xFFB94040),
                  size: 22,
                ),
                const SizedBox(width: 10),
                Text(
                  accepted
                      ? "Appointment has been accepted"
                      : "Appointment has been declined",
                  style: TextStyle(
                    color: accepted
                        ? const Color(0xFF2C6045)
                        : const Color(0xFF943030),
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      decoration: BoxDecoration(
        color: _P.surface,
        border: Border(top: BorderSide(color: _P.rule)),
        boxShadow: [
          BoxShadow(
            color: _P.deep.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: _isUpdating ? null : () => _updateStatus('2'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFFB94040),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(color: Color(0xFFE8BBBB)),
                  ),
                ),
                child: const Text(
                  "Decline",
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                onPressed: _isUpdating ? null : () => _updateStatus('1'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _P.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isUpdating
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.check_rounded, size: 18),
                          SizedBox(width: 6),
                          Text(
                            "Accept",
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ── Reusable sub-widgets ────────────────────────────────────────────────────

class _DarkIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _DarkIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.12),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white.withOpacity(0.1)),
        ),
        child: Icon(icon, color: Colors.white, size: 17),
      ),
    );
  }
}

class _ContactPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _ContactPill({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: _P.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _P.deep.withOpacity(0.05),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_P.soft, _P.background],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: _P.primary, size: 18),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: _P.inkMuted,
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                value,
                style: const TextStyle(
                  color: _P.inkDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  final String message;
  const _ErrorBanner({required this.message});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3F3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE8BBBB)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFB94040),
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: Color(0xFF943030), fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}
