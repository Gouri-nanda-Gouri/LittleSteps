import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'chat_page.dart';
import 'parentprofile.dart';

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

class Parentlist extends StatefulWidget {
  const Parentlist({super.key});

  @override
  State<Parentlist> createState() => _ParentlistState();
}

class _ParentlistState extends State<Parentlist>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  List<Map<String, dynamic>> allPatients = [];
  List<Map<String, dynamic>> filteredPatients = [];
  bool _isLoading = true;
  String _searchQuery = "";

  final TextEditingController _searchCtrl = TextEditingController();
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _fetchPatients();
  }

  @override
  void dispose() {
    _fadeCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  // ── Data ───────────────────────────────────────────────────────────────────

  Future<void> _fetchPatients() async {
    setState(() => _isLoading = true);
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final List<dynamic> data = await supabase
          .from('tbl_appointment')
          .select(
            'tbl_parent(parent_id, parent_name, parent_photo, parent_contact)',
          )
          .eq('psychologist_id', user.id);

      final uniqueIds = <String>{};
      final uniquePatients = <Map<String, dynamic>>[];

      for (var item in data) {
        final parent = item['tbl_parent'] as Map<String, dynamic>?;
        if (parent != null &&
            !uniqueIds.contains(parent['parent_id'].toString())) {
          uniqueIds.add(parent['parent_id'].toString());
          uniquePatients.add(parent);
        }
      }

      setState(() {
        allPatients = uniquePatients;
        filteredPatients = uniquePatients;
        _isLoading = false;
      });
      _fadeCtrl.forward(from: 0);
    } catch (e) {
      debugPrint("Error fetching patients: $e");
      setState(() => _isLoading = false);
    }
  }

  void _filterSearch(String query) {
    setState(() {
      _searchQuery = query;
      filteredPatients = allPatients
          .where(
            (p) => p['parent_name'].toString().toLowerCase().contains(
              query.toLowerCase(),
            ),
          )
          .toList();
    });
  }

  void _clearSearch() {
    _searchCtrl.clear();
    _filterSearch("");
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          _buildSearchBar(),
          if (!_isLoading && allPatients.isNotEmpty) _buildResultsHeader(),
          Expanded(
            child: _isLoading
                ? Center(child: CircularProgressIndicator(color: _T.primary))
                : filteredPatients.isEmpty
                ? _buildEmptyState()
                : FadeTransition(
                    opacity: _fadeAnim,
                    child: RefreshIndicator(
                      onRefresh: _fetchPatients,
                      color: _T.primary,
                      backgroundColor: _T.surface,
                      child: ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        itemCount: filteredPatients.length,
                        itemBuilder: (context, index) =>
                            _buildPatientCard(filteredPatients[index], index),
                      ),
                    ),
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
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: _T.inkDark,
          size: 18,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        "My Patients",
        style: TextStyle(
          color: _T.inkDark,
          fontWeight: FontWeight.w800,
          fontSize: 17,
          letterSpacing: -0.3,
        ),
      ),
      centerTitle: true,
      actions: [
        Container(
          margin: const EdgeInsets.only(right: 12),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _T.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _T.rule),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.people_alt_rounded, color: _T.primary, size: 14),
              const SizedBox(width: 5),
              Text(
                "${allPatients.length}",
                style: TextStyle(
                  color: _T.primary,
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── Search Bar ─────────────────────────────────────────────────────────────

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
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
                controller: _searchCtrl,
                onChanged: _filterSearch,
                style: TextStyle(
                  color: _T.inkDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
                decoration: InputDecoration(
                  hintText: "Search by patient name…",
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
            if (_searchQuery.isNotEmpty)
              GestureDetector(
                onTap: _clearSearch,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: _T.soft,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    color: _T.inkMuted,
                    size: 13,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ── Results header ─────────────────────────────────────────────────────────

  Widget _buildResultsHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        children: [
          Text(
            _searchQuery.isNotEmpty
                ? "${filteredPatients.length} result${filteredPatients.length == 1 ? '' : 's'} for \"$_searchQuery\""
                : "All patients",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _T.inkMuted,
            ),
          ),
        ],
      ),
    );
  }

  // ── Patient Card ───────────────────────────────────────────────────────────

  Widget _buildPatientCard(Map<String, dynamic> patient, int index) {
    final photoUrl = patient['parent_photo'] as String?;
    final name = patient['parent_name'] ?? "Unknown Name";
    final contact = patient['parent_contact'] ?? 'N/A';

    // Generate a subtle accent from index for avatar fallback bg variety
    final avatarBg = index.isEven
        ? _T.primary.withOpacity(0.1)
        : _T.medium.withOpacity(0.12);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                Parentprofile(parentId: patient['parent_id'].toString()),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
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
          child: Row(
            children: [
              // Avatar with gradient ring
              Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [_T.medium, _T.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: avatarBg,
                  backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                      ? NetworkImage(photoUrl)
                      : null,
                  child: (photoUrl == null || photoUrl.isEmpty)
                      ? Text(
                          name.isNotEmpty ? name[0].toUpperCase() : "?",
                          style: TextStyle(
                            color: _T.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),

              // Name + contact
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: _T.inkDark,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(
                          Icons.phone_outlined,
                          size: 12,
                          color: _T.inkMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          contact,
                          style: TextStyle(
                            fontSize: 12,
                            color: _T.inkMuted,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Action buttons
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Chat button
                  GestureDetector(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatPage(
                          receiverId: patient['parent_id'].toString(),
                          receiverName: patient['parent_name'] ?? "Parent",
                          receiverPhoto: patient['parent_photo'],
                        ),
                      ),
                    ),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: _T.primary.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: _T.rule),
                      ),
                      child: Icon(
                        Icons.chat_bubble_outline_rounded,
                        color: _T.primary,
                        size: 17,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // View profile chevron
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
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
                    child: const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white,
                      size: 20,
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

  // ── Empty State ────────────────────────────────────────────────────────────

  Widget _buildEmptyState() {
    final isSearch = _searchQuery.isNotEmpty;
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: _T.surface,
              shape: BoxShape.circle,
              border: Border.all(color: _T.rule),
            ),
            child: Icon(
              isSearch ? Icons.search_off_rounded : Icons.person_search_rounded,
              size: 36,
              color: _T.soft,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isSearch ? "No patient found" : "No patients yet",
            style: TextStyle(
              color: _T.inkDark,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            isSearch
                ? "Try a different name"
                : "Patients will appear once\nan appointment is booked",
            textAlign: TextAlign.center,
            style: TextStyle(color: _T.inkMuted, fontSize: 13, height: 1.5),
          ),
          if (isSearch) ...[
            const SizedBox(height: 20),
            GestureDetector(
              onTap: _clearSearch,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: _T.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _T.primary.withOpacity(0.2)),
                ),
                child: Text(
                  "Clear search",
                  style: TextStyle(
                    color: _T.primary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
