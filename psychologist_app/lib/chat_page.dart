import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:timeago/timeago.dart' as timeago;

class ChatPage extends StatefulWidget {
  final String receiverId;
  final String receiverName;
  final String? receiverPhoto;

  const ChatPage({
    super.key,
    required this.receiverId,
    required this.receiverName,
    this.receiverPhoto,
  });

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioRecorder _audioRecorder = AudioRecorder();
  final AudioPlayer _audioPlayer = AudioPlayer();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isRecording = false;
  String? _replyToId;
  Map<String, dynamic>? _replyingToMessage;

  late final RealtimeChannel _chatChannel;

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

  @override
  void initState() {
    super.initState();
    _fetchMessages();
    _subscribeToMessages();
    _markAsRead();
    _messageController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _audioRecorder.dispose();
    _audioPlayer.dispose();
    supabase.removeChannel(_chatChannel);
    super.dispose();
  }

  void _subscribeToMessages() {
    final myId = supabase.auth.currentUser?.id;
    if (myId == null) return;

    _chatChannel = supabase
        .channel('public:tbl_chat')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tbl_chat',
          callback: (payload) {
            if (payload.eventType == PostgresChangeEvent.insert) {
              final newMessage = payload.newRecord;
              bool isRelevant = false;
              // Message from me to receiver
              if (newMessage['from_psychologistid'] == myId &&
                  newMessage['to_parentid'] == widget.receiverId) {
                isRelevant = true;
              }
              // Message from receiver to me
              if (newMessage['from_parentid'] == widget.receiverId &&
                  newMessage['to_psychologistid'] == myId) {
                isRelevant = true;
              }
              if (isRelevant) {
                setState(() {
                  // Avoid duplicates
                  if (!_messages.any(
                    (m) => m['chat_id'] == newMessage['chat_id'],
                  )) {
                    _messages.insert(0, newMessage);
                  }
                });
                if (newMessage['from_parentid'] == widget.receiverId) {
                  _markAsRead();
                }
              }
            } else if (payload.eventType == PostgresChangeEvent.delete) {
              setState(() {
                _messages.removeWhere(
                  (m) => m['chat_id'] == payload.oldRecord['chat_id'],
                );
              });
            }
          },
        )
        .subscribe();
  }

  Future<void> _fetchMessages() async {
    final myId = supabase.auth.currentUser?.id;
    if (myId == null) return;

    try {
      final response = await supabase
          .from('tbl_chat')
          .select()
          .or(
            'and(from_psychologistid.eq.$myId,to_parentid.eq.${widget.receiverId}),'
            'and(from_parentid.eq.${widget.receiverId},to_psychologistid.eq.$myId)',
          )
          .order('created_at', ascending: false);

      setState(() {
        _messages = List<Map<String, dynamic>>.from(response);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint("Error fetching messages: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _markAsRead() async {
    try {
      final myId = supabase.auth.currentUser?.id;
      if (myId == null) return;
      await supabase
          .from('tbl_chat')
          .update({'chat_isread': true})
          .eq('from_parentid', widget.receiverId)
          .eq('to_psychologistid', myId)
          .eq('chat_isread', false);
    } catch (e) {
      debugPrint("Error marking as read: $e");
    }
  }

  Future<void> _sendMessage({String? text, String? fileUrl}) async {
    if ((text == null || text.trim().isEmpty) && fileUrl == null) return;

    final myId = supabase.auth.currentUser?.id;
    if (myId == null) return;

    final messageData = {
      'from_psychologistid': myId,
      'to_parentid': widget.receiverId,
      'chat_content': text,
      'chat_file': fileUrl,
      'chat_replyto': _replyToId,
      'created_at': DateTime.now().toIso8601String(),
      'chat_isread': false,
    };

    try {
      await supabase.from('tbl_chat').insert(messageData);
      _messageController.clear();
      setState(() {
        _replyToId = null;
        _replyingToMessage = null;
      });
    } catch (e) {
      _showSnackBar("Error sending message: $e", isError: true);
    }
  }

  Future<void> _pickFile(FileType type) async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(type: type);
    if (result != null && result.files.single.path != null) {
      File file = File(result.files.single.path!);
      String fileName =
          "${DateTime.now().millisecondsSinceEpoch}_${result.files.single.name}";
      try {
        await supabase.storage.from('chat_files').upload(fileName, file);
        final String publicUrl = supabase.storage
            .from('chat_files')
            .getPublicUrl(fileName);
        _sendMessage(fileUrl: publicUrl);
      } catch (e) {
        debugPrint("Upload error: $e");
        _showSnackBar("Upload error: $e", isError: true);
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final directory = await getTemporaryDirectory();
        final path =
            '${directory.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(const RecordConfig(), path: path);
        setState(() => _isRecording = true);
      }
    } catch (e) {
      debugPrint("Recording error: $e");
      _showSnackBar("Recording error: $e", isError: true);
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() => _isRecording = false);
      if (path != null) {
        File file = File(path);
        String fileName = "voice_${DateTime.now().millisecondsSinceEpoch}.m4a";
        await supabase.storage.from('chat_files').upload(fileName, file);
        final String publicUrl = supabase.storage
            .from('chat_files')
            .getPublicUrl(fileName);
        _sendMessage(fileUrl: publicUrl);
      }
    } catch (e) {
      debugPrint("Stop recording error: $e");
      _showSnackBar("Stop recording error: $e", isError: true);
    }
  }

  Future<void> _deleteMessage(String chatId) async {
    try {
      await supabase.from('tbl_chat').delete().eq('chat_id', chatId);
      setState(() {
        _messages.removeWhere((m) => m['chat_id'].toString() == chatId);
      });
    } catch (e) {
      debugPrint("Delete error: $e");
    }
  }

  Future<void> _clearChat() async {
    final myId = supabase.auth.currentUser?.id;
    if (myId == null) return;
    try {
      await supabase
          .from('tbl_chat')
          .delete()
          .or(
            'and(from_psychologistid.eq.$myId,to_parentid.eq.${widget.receiverId}),'
            'and(from_parentid.eq.${widget.receiverId},to_psychologistid.eq.$myId)',
          );
      setState(() => _messages.clear());
    } catch (e) {
      debugPrint("Clear chat error: $e");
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

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Widget _buildDateDivider(String createdAt) {
    final date = DateTime.parse(createdAt);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final msgDay = DateTime(date.year, date.month, date.day);
    String label;
    if (msgDay == today) {
      label = 'Today';
    } else if (msgDay == yesterday) {
      label = 'Yesterday';
    } else {
      label = DateFormat('MMM d, yyyy').format(date);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          const Expanded(child: Divider(color: rule)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: soft.withOpacity(0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 10,
                color: inkMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Expanded(child: Divider(color: rule)),
        ],
      ),
    );
  }

  Widget _buildRepliedHeader(String replyId, bool isMe) {
    final repliedMsg = _messages.firstWhere(
      (m) => m['chat_id'].toString() == replyId,
      orElse: () => {},
    );
    if (repliedMsg.isEmpty) return const SizedBox();
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: soft.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: const Border(left: BorderSide(color: primary, width: 3)),
      ),
      child: Text(
        repliedMsg['chat_content'] ?? 'Attachment',
        style: const TextStyle(
          fontSize: 11,
          color: inkMuted,
          fontStyle: FontStyle.italic,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildReplyPreview() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: rule)),
      ),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 36,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [deep, primary],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Replying to',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: primary,
                  ),
                ),
                Text(
                  _replyingToMessage?['chat_content'] ?? 'Attachment',
                  style: const TextStyle(fontSize: 12, color: inkMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => setState(() {
              _replyingToMessage = null;
              _replyToId = null;
            }),
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(Icons.close_rounded, size: 14, color: inkMuted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(Map<String, dynamic> msg, bool isMe) {
    final timestamp = DateTime.parse(msg['created_at']);
    final timeStr = DateFormat('hh:mm a').format(timestamp);
    final fileUrl = msg['chat_file']?.toString() ?? '';
    final isImage = fileUrl.toLowerCase().contains(
      RegExp(r'\.(jpg|jpeg|png|gif)'),
    );
    final isVoice = fileUrl.toLowerCase().contains('.m4a');
    final isFile = fileUrl.isNotEmpty && !isImage && !isVoice;

    return GestureDetector(
      onLongPress: () => _showOptions(msg, isMe),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: isMe
              ? CrossAxisAlignment.end
              : CrossAxisAlignment.start,
          children: [
            if (msg['chat_replyto'] != null)
              _buildRepliedHeader(msg['chat_replyto'].toString(), isMe),
            Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: isMe
                    ? const LinearGradient(
                        colors: [deep, primary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      )
                    : null,
                color: isMe ? null : surface,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: isMe ? const Radius.circular(16) : Radius.zero,
                  bottomRight: isMe ? Radius.zero : const Radius.circular(16),
                ),
                border: isMe ? null : Border.all(color: rule),
                boxShadow: [
                  BoxShadow(
                    color: isMe
                        ? primary.withOpacity(0.2)
                        : primary.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isImage)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: CachedNetworkImage(
                        imageUrl: fileUrl,
                        placeholder: (_, __) => Container(
                          height: 150,
                          color: soft.withOpacity(0.3),
                        ),
                        errorWidget: (_, __, ___) => const Icon(
                          Icons.broken_image_outlined,
                          color: inkMuted,
                        ),
                      ),
                    ),
                  if (isVoice) _VoicePlayer(url: fileUrl, isMe: isMe),
                  if (isFile)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? Colors.white.withOpacity(0.15)
                            : soft.withOpacity(0.4),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.insert_drive_file_outlined,
                            color: isMe ? Colors.white : primary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Attachment',
                              style: TextStyle(
                                color: isMe ? Colors.white : inkDark,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (msg['chat_content'] != null &&
                      msg['chat_content'].toString().isNotEmpty) ...[
                    if (isImage || isVoice || isFile) const SizedBox(height: 6),
                    Text(
                      msg['chat_content'],
                      style: TextStyle(
                        color: isMe ? Colors.white : inkDark,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        timeStr,
                        style: TextStyle(
                          color: isMe
                              ? Colors.white.withOpacity(0.65)
                              : inkMuted,
                          fontSize: 9,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 4),
                        Icon(
                          msg['chat_isread'] == true
                              ? Icons.done_all_rounded
                              : Icons.done_rounded,
                          size: 12,
                          color: Colors.white.withOpacity(0.65),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    final hasText = _messageController.text.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: rule)),
      ),
      child: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            GestureDetector(
              onTap: _showAttachmentSheet,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add_rounded, color: primary, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                constraints: const BoxConstraints(maxHeight: 120),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: rule),
                ),
                child: TextField(
                  controller: _messageController,
                  maxLines: 5,
                  minLines: 1,
                  style: const TextStyle(
                    fontSize: 14,
                    color: inkDark,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Type a message...',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: inkMuted.withOpacity(0.6),
                    ),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: hasText
                  ? () => _sendMessage(text: _messageController.text)
                  : null,
              onLongPress: hasText ? null : _startRecording,
              onLongPressUp: hasText ? null : _stopRecording,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isRecording
                        ? [danger, const Color(0xFF7A2040)]
                        : [deep, primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (_isRecording ? danger : primary).withOpacity(
                        0.35,
                      ),
                      blurRadius: _isRecording ? 14 : 8,
                      spreadRadius: _isRecording ? 2 : 0,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Icon(
                  _isRecording
                      ? Icons.mic_rounded
                      : (hasText ? Icons.send_rounded : Icons.mic_outlined),
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAttachmentSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 32),
        decoration: const BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 20, top: 6),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: rule,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(
              'Share Media',
              style: GoogleFonts.playfairDisplay(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: inkDark,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _sheetItem(
                  Icons.image_outlined,
                  'Gallery',
                  [medium, primary],
                  () {
                    Navigator.pop(context);
                    _pickFile(FileType.image);
                  },
                ),
                _sheetItem(
                  Icons.insert_drive_file_outlined,
                  'Document',
                  [const Color(0xFFD4820A), const Color(0xFFB86E00)],
                  () {
                    Navigator.pop(context);
                    _pickFile(FileType.any);
                  },
                ),
                _sheetItem(
                  Icons.camera_alt_outlined,
                  'Camera',
                  [const Color(0xFF3D9A6B), const Color(0xFF2D7A57)],
                  () async {
                    Navigator.pop(context);
                    final XFile? image = await ImagePicker().pickImage(
                      source: ImageSource.camera,
                    );
                    if (image != null) {
                      _pickFile(FileType.image);
                    }
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _sheetItem(
    IconData icon,
    String label,
    List<Color> gradient,
    VoidCallback onTap,
  ) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: gradient,
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: gradient[0].withOpacity(0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: inkDark,
            ),
          ),
        ],
      ),
    );
  }

  void _showOptions(Map<String, dynamic> msg, bool isMe) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        decoration: const BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: rule,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            ListTile(
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.reply_rounded,
                  color: primary,
                  size: 18,
                ),
              ),
              title: const Text(
                'Reply',
                style: TextStyle(fontWeight: FontWeight.w700, color: inkDark),
              ),
              onTap: () {
                Navigator.pop(context);
                setState(() {
                  _replyToId = msg['chat_id'].toString();
                  _replyingToMessage = msg;
                });
              },
            ),
            if (isMe)
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDE8EE),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.delete_outline_rounded,
                    color: danger,
                    size: 18,
                  ),
                ),
                title: const Text(
                  'Delete Message',
                  style: TextStyle(fontWeight: FontWeight.w700, color: danger),
                ),
                onTap: () {
                  Navigator.pop(context);
                  _deleteMessage(msg['chat_id'].toString());
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final initials = widget.receiverName
        .trim()
        .split(' ')
        .where((e) => e.isNotEmpty)
        .map((e) => e[0])
        .take(2)
        .join()
        .toUpperCase();

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: surface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        shadowColor: rule,
        leading: Padding(
          padding: const EdgeInsets.all(10),
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
                border: Border.all(color: rule),
              ),
              child: const Icon(
                Icons.arrow_back_ios_new_rounded,
                color: primary,
                size: 14,
              ),
            ),
          ),
        ),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [medium, primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: soft,
                backgroundImage: widget.receiverPhoto != null
                    ? NetworkImage(widget.receiverPhoto!)
                    : null,
                child: widget.receiverPhoto == null
                    ? Text(
                        initials,
                        style: GoogleFonts.playfairDisplay(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: primary,
                        ),
                      )
                    : null,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.receiverName,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: inkDark,
                    ),
                  ),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: Color(0xFF3D9A6B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Text(
                        'Online',
                        style: TextStyle(
                          fontSize: 10,
                          color: Color(0xFF3D9A6B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.call_outlined, color: primary, size: 20),
            onPressed: () => _showSnackBar('Calling feature coming soon'),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'clear') _clearChat();
            },
            icon: const Icon(Icons.more_vert, color: primary, size: 20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            color: surface,
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'clear',
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFF9B3A5A),
                      size: 18,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'Clear Chat',
                      style: TextStyle(
                        color: Color(0xFF9B3A5A),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: primary,
                      strokeWidth: 2,
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 16,
                    ),
                    reverse: true,
                    controller: _scrollController,
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      // Correcting isMe logic: in this context it checks psychologist sender field
                      final isMe = msg['from_psychologistid'] != null;
                      bool showDate = false;
                      if (index == _messages.length - 1) {
                        showDate = true;
                      } else {
                        final curr = DateTime.parse(msg['created_at']);
                        final prev = DateTime.parse(
                          _messages[index + 1]['created_at'],
                        );
                        showDate = !_isSameDay(curr, prev);
                      }

                      return Column(
                        children: [
                          if (showDate) _buildDateDivider(msg['created_at']),
                          _buildMessageBubble(msg, isMe),
                        ],
                      );
                    },
                  ),
          ),
          if (_replyingToMessage != null) _buildReplyPreview(),
          _buildMessageInput(),
        ],
      ),
    );
  }
}

class _VoicePlayer extends StatefulWidget {
  final String url;
  final bool isMe;
  const _VoicePlayer({required this.url, required this.isMe});

  @override
  State<_VoicePlayer> createState() => _VoicePlayerState();
}

class _VoicePlayerState extends State<_VoicePlayer> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    _player.onDurationChanged.listen((d) => setState(() => _duration = d));
    _player.onPositionChanged.listen((p) => setState(() => _position = p));
    _player.onPlayerComplete.listen((_) => setState(() => _isPlaying = false));
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  static const Color _voicePrimary = Color(0xFF7B5EA7);
  static const Color _voiceInkMuted = Color(0xFF7B6A9A);

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = twoDigits(d.inMinutes.remainder(60));
    final seconds = twoDigits(d.inSeconds.remainder(60));
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      child: Row(
        children: [
          GestureDetector(
            onTap: () async {
              if (_isPlaying) {
                await _player.pause();
                setState(() => _isPlaying = false);
              } else {
                await _player.play(UrlSource(widget.url));
                setState(() => _isPlaying = true);
              }
            },
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: widget.isMe
                    ? Colors.white.withOpacity(0.2)
                    : const Color(0xFFD4C4EE),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: widget.isMe ? Colors.white : _voicePrimary,
                size: 18,
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
              ),
              child: Slider(
                value: _position.inSeconds.toDouble(),
                max: _duration.inSeconds.toDouble() > 0
                    ? _duration.inSeconds.toDouble()
                    : 1.0,
                onChanged: (v) => _player.seek(Duration(seconds: v.toInt())),
                activeColor: widget.isMe ? Colors.white : _voicePrimary,
                inactiveColor: widget.isMe
                    ? Colors.white24
                    : const Color(0xFFE6DDF5),
              ),
            ),
          ),
          Text(
            _formatDuration(_duration - _position),
            style: TextStyle(
              color: widget.isMe
                  ? Colors.white.withOpacity(0.7)
                  : _voiceInkMuted,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
