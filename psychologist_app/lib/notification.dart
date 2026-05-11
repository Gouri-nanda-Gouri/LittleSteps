import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

class PsychologistNotificationPage extends StatefulWidget {
  const PsychologistNotificationPage({super.key});

  @override
  State<PsychologistNotificationPage> createState() =>
      _PsychologistNotificationPageState();
}

class _PsychologistNotificationPageState
    extends State<PsychologistNotificationPage> {
  final supabase = Supabase.instance.client;
  List<Map<String, dynamic>> notifications = [];
  bool loading = true;

  // ── Lavender Palette ────────────────────────────────────────────────────────
  static const Color deep = Color(0xFF2D1B5E);
  static const Color primary = Color(0xFF7B5EA7);
  static const Color soft = Color(0xFFD4C4EE);
  static const Color background = Color(0xFFF0EBF9);
  static const Color inkMuted = Color(0xFF7B6A9A);
  static const Color surface = Color(0xFFFFFFFF);

  @override
  void initState() {
    super.initState();
    getNotifications();
  }

  Future<void> getNotifications() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      // Fetching notifications where psychologist_id matches current user
      final response = await supabase
          .from('tbl_notification')
          .select()
          .eq('psychologist_id', user.id) // Target Psychologist
          .order('created_at', ascending: false);

      if (mounted) {
        setState(() {
          notifications = List<Map<String, dynamic>>.from(response);
          loading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching psychologist notifications: $e");
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> markAsRead(dynamic id) async {
    try {
      await supabase
          .from('tbl_notification')
          .update({'is_read': true})
          .eq('notification_id', id); // Using notification_id as primary key
      getNotifications();
    } catch (e) {
      debugPrint("Error marking as read: $e");
    }
  }

  Future<void> deleteNotification(dynamic id, int index) async {
    try {
      // Optimistic UI update
      setState(() {
        notifications.removeAt(index);
      });

      await supabase
          .from('tbl_notification')
          .delete()
          .eq('notification_id', id);
    } catch (e) {
      debugPrint("Error deleting notification: $e");
      getNotifications(); // Reload on error
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: deep,
            size: 18,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          "Notifications",
          style: GoogleFonts.playfairDisplay(
            fontWeight: FontWeight.bold,
            color: deep,
            fontSize: 22,
          ),
        ),
        centerTitle: true,
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator(color: primary))
          : notifications.isEmpty
          ? _buildEmptyState()
          : RefreshIndicator(
              onRefresh: getNotifications,
              color: primary,
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                itemCount: notifications.length,
                itemBuilder: (context, index) {
                  final data = notifications[index];
                  bool isRead = data['is_read'] ?? false;
                  DateTime createdAt = data['created_at'] != null
                      ? DateTime.parse(data['created_at'])
                      : DateTime.now();

                  return Dismissible(
                    key: Key(data['notification_id'].toString()),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) =>
                        deleteNotification(data['notification_id'], index),
                    background: _buildDeleteBackground(),
                    child: GestureDetector(
                      onTap: () => markAsRead(data['notification_id']),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: isRead ? surface.withOpacity(0.6) : surface,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: isRead
                              ? []
                              : [
                                  BoxShadow(
                                    color: primary.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                          border: Border.all(
                            color: isRead ? Colors.transparent : soft,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            _buildIcon(isRead),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    data['notification_title'] ?? "New Update",
                                    style: TextStyle(
                                      fontWeight: isRead
                                          ? FontWeight.w600
                                          : FontWeight.w800,
                                      color: deep,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    data['notification_message'] ?? "",
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: isRead
                                          ? inkMuted.withOpacity(0.7)
                                          : inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    DateFormat(
                                      'MMM d, h:mm a',
                                    ).format(createdAt),
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: inkMuted.withOpacity(0.6),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isRead)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _buildIcon(bool isRead) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: isRead ? background : soft.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(
        isRead
            ? Icons.notifications_none_rounded
            : Icons.notifications_active_rounded,
        color: isRead ? inkMuted : primary,
        size: 22,
      ),
    );
  }

  Widget _buildDeleteBackground() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        color: Colors.redAccent.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      alignment: Alignment.centerRight,
      child: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.notifications_off_outlined,
            size: 80,
            color: soft.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            "No notifications yet",
            style: GoogleFonts.playfairDisplay(
              color: inkMuted,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "We'll notify you when you have new bookings\nor messages.",
            textAlign: TextAlign.center,
            style: TextStyle(color: inkMuted.withOpacity(0.7), fontSize: 14),
          ),
        ],
      ),
    );
  }
}
