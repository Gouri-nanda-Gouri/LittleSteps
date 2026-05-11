import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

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

class Communitypost extends StatefulWidget {
  const Communitypost({super.key});

  @override
  State<Communitypost> createState() => _CommunitypostState();
}

class _CommunitypostState extends State<Communitypost>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;

  bool isShowingMyPosts = false;
  String searchQuery = "";

  final ImagePicker _picker = ImagePicker();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  int _selectedCommentStatus = 2;
  XFile? _tempPickedFile;
  bool _isUploading = false;

  Map<int, bool> userLikes = {};
  Map<int, int> likeCounts = {};

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _loadInitialLikeData();
  }

  @override
  void dispose() {
    _animController.dispose();
    _titleController.dispose();
    _descController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // ── Like logic ─────────────────────────────────────────────────────────────

  Future<void> _loadInitialLikeData() async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;
    try {
      final myLikes = await supabase
          .from('tbl_like')
          .select('post_id')
          .eq('psychologist_id', userId);
      final allLikes = await supabase.from('tbl_like').select('post_id');
      Map<int, bool> tempUserLikes = {};
      Map<int, int> tempLikeCounts = {};
      for (var r in myLikes) tempUserLikes[r['post_id']] = true;
      for (var r in allLikes) {
        int pid = r['post_id'];
        tempLikeCounts[pid] = (tempLikeCounts[pid] ?? 0) + 1;
      }
      setState(() {
        userLikes = tempUserLikes;
        likeCounts = tempLikeCounts;
      });
    } catch (e) {
      debugPrint("Init Load Error: $e");
    }
  }

  Future<void> _likePost(int postId) async {
    final userId = supabase.auth.currentUser?.id;
    if (userId == null) return;
    setState(() {
      if (userLikes[postId] == true) {
        userLikes[postId] = false;
        likeCounts[postId] = (likeCounts[postId] ?? 1) - 1;
      } else {
        userLikes[postId] = true;
        likeCounts[postId] = (likeCounts[postId] ?? 0) + 1;
      }
    });
    try {
      if (userLikes[postId] == false) {
        await supabase
            .from('tbl_like')
            .delete()
            .eq('post_id', postId)
            .eq('psychologist_id', userId);
      } else {
        await supabase.from('tbl_like').insert({
          'post_id': postId,
          'psychologist_id': userId,
        });
      }
    } catch (e) {
      debugPrint("Like Sync Error: $e");
      _loadInitialLikeData();
    }
  }

  // ── Fetch posts with joined names ──────────────────────────────────────────

  Future<List<Map<String, dynamic>>> _fetchPostsWithNames() async {
    final posts = await supabase
        .from('tbl_post')
        .select()
        .order('post_id', ascending: false);

    final enriched = await Future.wait(
      posts.map((post) async {
        final p = Map<String, dynamic>.from(post);

        if (p['psychologist_id'] != null) {
          final psych = await supabase
              .from('tbl_psychologist')
              .select('psychologist_name')
              .eq('psychologist_id', p['psychologist_id'])
              .maybeSingle();
          p['_author_name'] = psych?['psychologist_name'] ?? 'Psychologist';
        } else if (p['parent_id'] != null) {
          final parent = await supabase
              .from('tbl_parent')
              .select('parent_name')
              .eq('parent_id', p['parent_id'])
              .maybeSingle();
          p['_author_name'] = parent?['parent_name'] ?? 'Parent User';
        } else {
          p['_author_name'] = 'Unknown';
        }

        return p;
      }),
    );

    return enriched;
  }

  // ── Post submission ────────────────────────────────────────────────────────

  Future<void> _submitPost(StateSetter setModalState) async {
    if (_titleController.text.trim().isEmpty) {
      _showSnackBar("Please enter a title", isError: true);
      return;
    }
    setState(() => _isUploading = true);
    setModalState(() => _isUploading = true);
    String? fileUrl;
    try {
      if (_tempPickedFile != null) {
        final fileName =
            '${DateTime.now().millisecondsSinceEpoch}_${_tempPickedFile!.name}';
        final path = 'uploads/$fileName';
        await supabase.storage
            .from('post_files')
            .upload(path, File(_tempPickedFile!.path));
        fileUrl = supabase.storage.from('post_files').getPublicUrl(path);
      }
      await supabase.from('tbl_post').insert({
        'post_title': _titleController.text.trim(),
        'post_details': _descController.text.trim(),
        'post_file': fileUrl,
        'comment_status': _selectedCommentStatus,
        'psychologist_id': supabase.auth.currentUser?.id,
        'parent_id': null,
      });
      if (mounted) {
        Navigator.pop(context);
        _showSnackBar("Post shared successfully!");
      }
    } catch (e) {
      debugPrint("Submission Error: $e");
      if (mounted) _showSnackBar("Error: $e", isError: true);
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
        setModalState(() => _isUploading = false);
      }
    }
  }

  void _showSnackBar(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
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

  // ── Add Post Sheet ─────────────────────────────────────────────────────────

  void _showAddPostSheet() {
    _tempPickedFile = null;
    _selectedCommentStatus = 2;
    _titleController.clear();
    _descController.clear();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (ctx, setModalState) => Container(
          decoration: const BoxDecoration(
            color: _T.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            left: 20,
            right: 20,
            top: 8,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: _T.rule,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // Header
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [_T.primary, _T.medium],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.edit_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      "Create Post",
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: _T.inkDark,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),

                // Title field
                _sheetFieldLabel("Title"),
                _sheetTextField(
                  controller: _titleController,
                  hint: "What's on your mind?",
                  icon: Icons.title_rounded,
                ),
                const SizedBox(height: 14),

                // Description field
                _sheetFieldLabel("Description"),
                _sheetTextField(
                  controller: _descController,
                  hint: "Share more details...",
                  icon: Icons.notes_rounded,
                  maxLines: 3,
                ),
                const SizedBox(height: 18),

                // Comment options
                _sheetFieldLabel("Who can comment?"),
                Row(
                  children: [
                    _commentOption(
                      ctx,
                      setModalState,
                      2,
                      "Everyone",
                      Icons.public_rounded,
                    ),
                    const SizedBox(width: 10),
                    _commentOption(
                      ctx,
                      setModalState,
                      1,
                      "Psychologists",
                      Icons.psychology_outlined,
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // Image picker
                GestureDetector(
                  onTap: () async {
                    final img = await _picker.pickImage(
                      source: ImageSource.gallery,
                    );
                    if (img != null) setModalState(() => _tempPickedFile = img);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: _T.background,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _tempPickedFile != null ? _T.primary : _T.rule,
                        width: _tempPickedFile != null ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: _tempPickedFile != null
                                ? _T.primary.withOpacity(0.12)
                                : _T.soft.withOpacity(0.4),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            _tempPickedFile != null
                                ? Icons.check_circle_outline_rounded
                                : Icons.image_outlined,
                            color: _tempPickedFile != null
                                ? _T.primary
                                : _T.medium,
                            size: 17,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _tempPickedFile != null
                                ? _tempPickedFile!.name
                                : "Attach image (optional)",
                            style: TextStyle(
                              fontSize: 13,
                              color: _tempPickedFile != null
                                  ? _T.inkDark
                                  : _T.inkMuted,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (_tempPickedFile != null)
                          GestureDetector(
                            onTap: () =>
                                setModalState(() => _tempPickedFile = null),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: _T.soft,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close_rounded,
                                size: 12,
                                color: _T.inkMuted,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 22),

                // Submit button
                GestureDetector(
                  onTap: _isUploading ? null : () => _submitPost(setModalState),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    width: double.infinity,
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _isUploading
                            ? [
                                _T.primary.withOpacity(0.4),
                                _T.medium.withOpacity(0.4),
                              ]
                            : [_T.deep, _T.primary],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: _isUploading
                          ? []
                          : [
                              BoxShadow(
                                color: _T.primary.withOpacity(0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                    ),
                    child: Center(
                      child: _isUploading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 16,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  "Share Post",
                                  style: GoogleFonts.playfairDisplay(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _commentOption(
    BuildContext ctx,
    StateSetter setModalState,
    int value,
    String label,
    IconData icon,
  ) {
    final isSelected = _selectedCommentStatus == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => setModalState(() => _selectedCommentStatus = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [_T.primary, _T.medium],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : _T.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? Colors.transparent : _T.rule,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: _T.primary.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 18,
                color: isSelected ? Colors.white : _T.inkMuted,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? Colors.white : _T.inkMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sheetFieldLabel(String label) => Padding(
    padding: const EdgeInsets.only(left: 2, bottom: 8),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w800,
        color: _T.inkMuted,
        letterSpacing: 0.3,
      ),
    ),
  );

  Widget _sheetTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(
        color: _T.inkDark,
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: _T.inkMuted.withOpacity(0.6), fontSize: 13),
        prefixIcon: Icon(icon, color: _T.medium, size: 18),
        filled: true,
        fillColor: _T.background,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _T.rule),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _T.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
    );
  }

  // ── Main Build ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final userId = supabase.auth.currentUser?.id;
    final postStream = supabase
        .from('tbl_post')
        .stream(primaryKey: ['post_id'])
        .order('post_id', ascending: false);

    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: _buildSearchBar(),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _buildTabSwitcher(),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: StreamBuilder<List<Map<String, dynamic>>>(
                stream: postStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return Center(
                      child: CircularProgressIndicator(color: _T.primary),
                    );
                  }
                  // Re-fetch with joined names on every stream update
                  return FutureBuilder<List<Map<String, dynamic>>>(
                    future: _fetchPostsWithNames(),
                    builder: (context, futureSnap) {
                      if (!futureSnap.hasData) {
                        return Center(
                          child: CircularProgressIndicator(color: _T.primary),
                        );
                      }
                      final posts = futureSnap.data!;
                      final filtered = posts.where((p) {
                        final matchesTab = isShowingMyPosts
                            ? p['psychologist_id'] == userId
                            : true;
                        return matchesTab &&
                            (p['post_title'] as String).toLowerCase().contains(
                              searchQuery.toLowerCase(),
                            );
                      }).toList();

                      if (filtered.isEmpty) return _buildEmptyState();

                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _buildPostCard(filtered[index]),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _T.background,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      title: Text(
        "Community",
        style: GoogleFonts.playfairDisplay(
          fontWeight: FontWeight.bold,
          color: _T.inkDark,
          fontSize: 20,
        ),
      ),
      actions: [
        GestureDetector(
          onTap: _showAddPostSheet,
          child: Container(
            margin: const EdgeInsets.only(right: 14),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_T.primary, _T.medium],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: _T.primary.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.add_rounded, color: Colors.white, size: 16),
                SizedBox(width: 4),
                Text(
                  "Post",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.search_rounded, color: _T.inkMuted, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _searchController,
              onChanged: (v) => setState(() => searchQuery = v),
              style: TextStyle(
                color: _T.inkDark,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
              decoration: InputDecoration(
                hintText: "Search posts...",
                hintStyle: TextStyle(
                  color: _T.inkMuted.withOpacity(0.6),
                  fontSize: 14,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          if (searchQuery.isNotEmpty)
            GestureDetector(
              onTap: () {
                _searchController.clear();
                setState(() => searchQuery = "");
              },
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: _T.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close_rounded, size: 13, color: _T.inkMuted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTabSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _T.rule),
      ),
      child: Row(
        children: [
          _tabOption(
            "My Posts",
            isShowingMyPosts,
            () => setState(() => isShowingMyPosts = true),
            icon: Icons.person_rounded,
          ),
          const SizedBox(width: 4),
          _tabOption(
            "All Posts",
            !isShowingMyPosts,
            () => setState(() => isShowingMyPosts = false),
            icon: Icons.public_rounded,
          ),
        ],
      ),
    );
  }

  Widget _tabOption(
    String label,
    bool isActive,
    VoidCallback onTap, {
    required IconData icon,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            gradient: isActive
                ? const LinearGradient(
                    colors: [_T.primary, _T.medium],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isActive ? null : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: _T.primary.withOpacity(0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : [],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: isActive ? Colors.white : _T.inkMuted,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isActive ? Colors.white : _T.inkMuted,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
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
              isShowingMyPosts ? Icons.edit_off_outlined : Icons.forum_outlined,
              size: 30,
              color: _T.soft,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isShowingMyPosts ? "No posts yet" : "Nothing to show",
            style: TextStyle(
              color: _T.inkDark,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isShowingMyPosts
                ? "Share your first post with the community"
                : "Try a different search",
            style: TextStyle(color: _T.inkMuted, fontSize: 13),
          ),
        ],
      ),
    );
  }

  // ── Post Card ──────────────────────────────────────────────────────────────

  Widget _buildPostCard(Map<String, dynamic> post) {
    final int pid = post['post_id'];
    final bool isLiked = userLikes[pid] ?? false;
    final int count = likeCounts[pid] ?? 0;
    final bool isPsychologistPost = post['psychologist_id'] != null;
    final bool isOwnPost =
        post['psychologist_id'] == supabase.auth.currentUser?.id;
    final String authorName =
        post['_author_name'] ??
        (isPsychologistPost ? 'Psychologist' : 'Parent User');

    return Container(
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Author row ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: isPsychologistPost
                          ? [_T.primary, _T.deep]
                          : [_T.medium, _T.soft],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: isPsychologistPost
                        ? _T.primary.withOpacity(0.15)
                        : _T.soft,
                    child: Icon(
                      isPsychologistPost
                          ? Icons.psychology_rounded
                          : Icons.person_rounded,
                      color: isPsychologistPost ? _T.deep : _T.inkMuted,
                      size: 17,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            authorName,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: _T.inkDark,
                              letterSpacing: -0.1,
                            ),
                          ),
                          if (isPsychologistPost) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: _T.primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                "Psychologist",
                                style: TextStyle(
                                  fontSize: 9,
                                  color: _T.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                          if (isOwnPost) ...[
                            const SizedBox(width: 5),
                            Icon(
                              Icons.check_circle_rounded,
                              color: _T.primary,
                              size: 14,
                            ),
                          ],
                        ],
                      ),
                      Text(
                        isPsychologistPost
                            ? "Verified Psychologist"
                            : "Parent User",
                        style: TextStyle(fontSize: 10, color: _T.inkMuted),
                      ),
                    ],
                  ),
                ),
                // Comment status badge
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _T.background,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: _T.rule),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        post['comment_status'] == 1
                            ? Icons.psychology_outlined
                            : Icons.public_rounded,
                        size: 10,
                        color: _T.inkMuted,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        post['comment_status'] == 1 ? "Psychologists" : "All",
                        style: TextStyle(
                          fontSize: 9,
                          color: _T.inkMuted,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Divider(color: _T.rule, height: 1),

          // ── Post content ──────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  post['post_title'] ?? "",
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: _T.inkDark,
                    letterSpacing: -0.2,
                  ),
                ),
                if ((post['post_details'] ?? "").isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    post['post_details'] ?? "",
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _T.inkMuted,
                      height: 1.5,
                    ),
                  ),
                ],
              ],
            ),
          ),

          // ── Attached image ────────────────────────────────────────────
          if (post['post_file'] != null) ...[
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.network(
                  post['post_file'],
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ],

          // ── Action row ────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              children: [
                // Comment button
                GestureDetector(
                  onTap: () => _showCommentsSheet(
                    pid,
                    post['psychologist_id'] ?? post['parent_id'],
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: _T.background,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _T.rule),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 14,
                          color: _T.primary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "Comment",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _T.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isOwnPost) ...[
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () => _deletePost(pid),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEBEE),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFEF5350).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline,
                            size: 14,
                            color: const Color(0xFFEF5350),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "Delete",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFFEF5350),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                // Like button
                Text(
                  _timeAgo(post['created_at']?.toString()),
                  style: TextStyle(
                    color: _T.inkMuted,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => _likePost(pid),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isLiked ? const Color(0xFFFFEBEE) : _T.background,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isLiked
                            ? const Color(0xFFEF5350).withOpacity(0.3)
                            : _T.rule,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isLiked
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          color: isLiked
                              ? const Color(0xFFEF5350)
                              : _T.inkMuted,
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "$count",
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: isLiked
                                ? const Color(0xFFEF5350)
                                : _T.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showCommentsSheet(int postId, String? ownerId) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CommentSheet(
        postId: postId,
        postOwnerId: ownerId,
        supabase: supabase,
      ),
    );
  }

  Future<void> _deletePost(int postId) async {
    try {
      await supabase.from('tbl_post').delete().eq('post_id', postId);
      setState(() {});
    } catch (e) {
      debugPrint("Delete Post Error: $e");
    }
  }

  String _timeAgo(String? dateTimeStr) {
    if (dateTimeStr == null || dateTimeStr.isEmpty) return "Just now";
    try {
      final dateTime = DateTime.parse(dateTimeStr);
      final diff = DateTime.now().difference(dateTime);
      if (diff.inDays > 1) return "${diff.inDays}d ago";
      if (diff.inDays == 1) return "1d ago";
      if (diff.inHours > 0) return "${diff.inHours}h ago";
      if (diff.inMinutes > 0) return "${diff.inMinutes}m ago";
      return "Just now";
    } catch (e) {
      return "Just now";
    }
  }
}

// ── Comment Sheet ──────────────────────────────────────────────────────────────

class _CommentSheet extends StatefulWidget {
  final int postId;
  final String? postOwnerId;
  final SupabaseClient supabase;

  const _CommentSheet({
    required this.postId,
    this.postOwnerId,
    required this.supabase,
  });

  @override
  State<_CommentSheet> createState() => _CommentSheetState();
}

class _CommentSheetState extends State<_CommentSheet> {
  final TextEditingController _commentController = TextEditingController();
  int? _replyingToId;
  String? _replyingToName;
  bool _isSending = false;

  // ── NEW HELPER: Fetch names for a list of comments ────────────────────────
  Future<List<Map<String, dynamic>>> _enrichCommentsWithNames(
    List<Map<String, dynamic>> comments,
  ) async {
    return await Future.wait(
      comments.map((comment) async {
        final c = Map<String, dynamic>.from(comment);

        if (c['psychologist_id'] != null) {
          final res = await widget.supabase
              .from('tbl_psychologist')
              .select('psychologist_name')
              .eq('psychologist_id', c['psychologist_id'])
              .maybeSingle();
          c['_author_name'] = res?['psychologist_name'] ?? 'Psychologist';
        } else if (c['parent_id'] != null) {
          final res = await widget.supabase
              .from('tbl_parent')
              .select('parent_name')
              .eq('parent_id', c['parent_id'])
              .maybeSingle();
          c['_author_name'] = res?['parent_name'] ?? 'Parent User';
        } else {
          c['_author_name'] = 'Unknown';
        }
        return c;
      }),
    );
  }

  Future<void> _submitComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) return;
    setState(() => _isSending = true);
    try {
      final userId = widget.supabase.auth.currentUser?.id;
      await widget.supabase.from('tbl_comment').insert({
        'post_id': widget.postId,
        'psychologist_id': userId, // Currently set for Psychologist app
        'comment_content': content,
        'parent_comment_id': _replyingToId,
      });
      _commentController.clear();
      setState(() {
        _replyingToId = null;
        _replyingToName = null;
      });
    } catch (e) {
      debugPrint("Comment Error: $e");
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _deleteComment(int commentId) async {
    try {
      await widget.supabase
          .from('tbl_comment')
          .delete()
          .eq('comment_id', commentId);
    } catch (e) {
      debugPrint("Delete Error: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = widget.supabase.auth.currentUser?.id;

    return Container(
      height: MediaQuery.of(context).size.height * 0.78,
      decoration: const BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: _T.rule,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _T.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: _T.primary,
                    size: 17,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  "Comments",
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: _T.inkDark,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Divider(color: _T.rule, height: 1),

          Expanded(
            child: StreamBuilder<List<Map<String, dynamic>>>(
              stream: widget.supabase
                  .from('tbl_comment')
                  .stream(primaryKey: ['comment_id'])
                  .eq('post_id', widget.postId)
                  .order('comment_id', ascending: true),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());

                // ── UPDATED: Use FutureBuilder to resolve names ────────────────
                return FutureBuilder<List<Map<String, dynamic>>>(
                  future: _enrichCommentsWithNames(snapshot.data!),
                  builder: (context, futureSnap) {
                    if (!futureSnap.hasData)
                      return const Center(child: CircularProgressIndicator());

                    final allComments = futureSnap.data!;
                    final rootComments = allComments
                        .where((c) => c['parent_comment_id'] == null)
                        .toList();

                    if (rootComments.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline_rounded,
                              size: 36,
                              color: _T.soft,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              "No comments yet",
                              style: TextStyle(
                                color: _T.inkMuted,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: rootComments.length,
                      itemBuilder: (context, index) {
                        final comment = rootComments[index];
                        final replies = allComments
                            .where(
                              (c) =>
                                  c['parent_comment_id'] ==
                                  comment['comment_id'],
                            )
                            .toList();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildCommentItem(comment, userId, isReply: false),
                            ...replies.map(
                              (r) => Padding(
                                padding: const EdgeInsets.only(left: 36),
                                child: _buildCommentItem(
                                  r,
                                  userId,
                                  isReply: true,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),

          // Reply indicator & Input row code remains the same...
          if (_replyingToId != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              color: _T.background,
              child: Row(
                children: [
                  const Icon(Icons.reply_rounded, size: 14, color: _T.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      "Replying to $_replyingToName",
                      style: const TextStyle(
                        fontSize: 12,
                        color: _T.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() {
                      _replyingToId = null;
                      _replyingToName = null;
                    }),
                    child: Container(
                      width: 20,
                      height: 20,
                      decoration: const BoxDecoration(
                        color: _T.soft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 12,
                        color: _T.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: _T.background,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: _T.rule),
                      ),
                      child: TextField(
                        controller: _commentController,
                        style: const TextStyle(color: _T.inkDark, fontSize: 14),
                        decoration: InputDecoration(
                          hintText: "Add a comment...",
                          hintStyle: TextStyle(
                            color: _T.inkMuted.withOpacity(0.6),
                            fontSize: 13,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: _isSending ? null : _submitComment,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: _isSending
                            ? null
                            : const LinearGradient(
                                colors: [_T.primary, _T.medium],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                        color: _isSending ? _T.soft : null,
                        shape: BoxShape.circle,
                        boxShadow: _isSending
                            ? []
                            : [
                                BoxShadow(
                                  color: _T.primary.withOpacity(0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ],
                      ),
                      child: _isSending
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                color: _T.primary,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(
                              Icons.send_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentItem(
    Map<String, dynamic> comment,
    String? currentUserId, {
    required bool isReply,
  }) {
    final bool isOwnComment =
        comment['psychologist_id'] == currentUserId ||
        comment['parent_id'] == currentUserId;
    final bool isPostOwner = widget.postOwnerId == currentUserId;
    final bool canDelete = isOwnComment || isPostOwner;
    final bool isPsych = comment['psychologist_id'] != null;

    // ── UPDATED: Use the enriched name ───────────────────────────────────────
    final String displayName = isOwnComment
        ? "You"
        : (comment['_author_name'] ?? (isPsych ? "Psychologist" : "Parent"));

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(1.5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: isPsych
                    ? [_T.primary, _T.medium]
                    : [_T.soft, _T.medium],
              ),
            ),
            child: CircleAvatar(
              radius: isReply ? 12 : 14,
              backgroundColor: isPsych ? _T.primary.withOpacity(0.12) : _T.soft,
              child: Icon(
                isPsych ? Icons.psychology_rounded : Icons.person_rounded,
                size: isReply ? 11 : 13,
                color: isPsych ? _T.primary : _T.inkMuted,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                  decoration: BoxDecoration(
                    color: isOwnComment
                        ? _T.primary.withOpacity(0.07)
                        : _T.background,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isOwnComment
                          ? _T.primary.withOpacity(0.2)
                          : _T.rule,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName, // SHOW NAME HERE
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: isPsych ? _T.primary : _T.inkDark,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        comment['comment_content'] ?? "",
                        style: const TextStyle(
                          fontSize: 13,
                          color: _T.inkDark,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 5),
                  child: Row(
                    children: [
                      if (!isReply)
                        GestureDetector(
                          onTap: () => setState(() {
                            _replyingToId = comment['comment_id'];
                            _replyingToName = displayName; // Use name here
                          }),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.reply_rounded,
                                size: 11,
                                color: _T.primary,
                              ),
                              SizedBox(width: 3),
                              Text(
                                "Reply",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _T.primary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (canDelete) ...[
                        if (!isReply) const SizedBox(width: 14),
                        GestureDetector(
                          onTap: () => _deleteComment(comment['comment_id']),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 11,
                                color: Colors.redAccent,
                              ),
                              SizedBox(width: 3),
                              Text(
                                "Delete",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
