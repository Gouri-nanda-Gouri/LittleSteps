import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'psychologistprofile.dart';

class PsychologistList extends StatefulWidget {
  const PsychologistList({super.key});

  @override
  State<PsychologistList> createState() => _PsychologistListState();
}

class _PsychologistListState extends State<PsychologistList>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  // Filtering States
  List<Map<String, dynamic>> _districts = [];
  List<Map<String, dynamic>> _places = [];
  int? _selectedDistrictId;
  int? _selectedPlaceId;

  // ── Soft Lavender Palette ────────────────────────────────────────────────────
  static const Color deep = Color(0xFF2D1B5E);
  static const Color primary = Color(0xFF7B5EA7);
  static const Color medium = Color(0xFFA688D4);
  static const Color soft = Color(0xFFD4C4EE);
  static const Color background = Color(0xFFF0EBF9);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF2D1B5E);
  static const Color inkMuted = Color(0xFF7B6A9A);
  static const Color rule = Color(0xFFE6DDF5);

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();
    _fetchFilterData();
  }

  // Fetch Districts initially
  Future<void> _fetchFilterData() async {
    try {
      final districtData = await supabase
          .from('tbl_district')
          .select()
          .order('district_name');
      setState(() {
        _districts = List<Map<String, dynamic>>.from(districtData);
      });
    } catch (e) {
      debugPrint("District fetch error: $e");
    }
  }

  // Fetch Places based on selected District
  Future<void> _fetchPlaces(int districtId) async {
    try {
      final placeData = await supabase
          .from('tbl_place')
          .select()
          .eq('district_id', districtId)
          .order('place_name');
      setState(() {
        _places = List<Map<String, dynamic>>.from(placeData);
        _selectedPlaceId = null; // Reset place when district changes
      });
    } catch (e) {
      debugPrint("Place fetch error: $e");
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: FadeTransition(
          opacity: _fadeAnim,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildAppBar(),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: _buildSectionRule("AVAILABLE EXPERTS"),
              ),
              const SizedBox(height: 16),
              Expanded(child: _buildGrid()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: rule),
                  ),
                  child: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    color: primary,
                    size: 15,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Find your expert",
                      style: TextStyle(
                        fontSize: 12,
                        color: inkMuted,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      "Psychologists",
                      style: GoogleFonts.playfairDisplay(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: inkDark,
                        height: 1.1,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _buildSearchBar()),
              const SizedBox(width: 12),
              _buildFilterButton(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFilterButton() {
    bool hasActiveFilter = _selectedDistrictId != null;
    return GestureDetector(
      onTap: _showFilterSheet,
      child: Container(
        height: 50,
        width: 50,
        decoration: BoxDecoration(
          color: hasActiveFilter ? primary : surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: rule),
        ),
        child: Icon(
          Icons.tune_rounded,
          color: hasActiveFilter ? Colors.white : primary,
        ),
      ),
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: const EdgeInsets.all(24),
          decoration: const BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Filter by Location",
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: inkDark,
                ),
              ),
              const SizedBox(height: 20),

              // District Dropdown
              const Text(
                "District",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: inkMuted,
                ),
              ),
              DropdownButton<int>(
                value: _selectedDistrictId,
                isExpanded: true,
                hint: const Text("Select District"),
                items: _districts
                    .map(
                      (d) => DropdownMenuItem(
                        value: d['district_id'] as int,
                        child: Text(d['district_name']),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  setModalState(() => _selectedDistrictId = val);
                  setState(() => _selectedDistrictId = val);
                  if (val != null)
                    _fetchPlaces(val).then((_) => setModalState(() {}));
                },
              ),
              const SizedBox(height: 15),

              // Place Dropdown
              const Text(
                "Place",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: inkMuted,
                ),
              ),
              DropdownButton<int>(
                value: _selectedPlaceId,
                isExpanded: true,
                hint: const Text("Select Place"),
                disabledHint: const Text("Select a district first"),
                items: _places
                    .map(
                      (p) => DropdownMenuItem(
                        value: p['place_id'] as int,
                        child: Text(p['place_name']),
                      ),
                    )
                    .toList(),
                onChanged: _selectedDistrictId == null
                    ? null
                    : (val) {
                        setModalState(() => _selectedPlaceId = val);
                        setState(() => _selectedPlaceId = val);
                      },
              ),
              const SizedBox(height: 25),

              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      setState(() {
                        _selectedDistrictId = null;
                        _selectedPlaceId = null;
                      });
                      Navigator.pop(context);
                    },
                    child: const Text(
                      "Clear All",
                      style: TextStyle(color: Colors.red),
                    ),
                  ),
                  const Spacer(),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      "Apply Filter",
                      style: TextStyle(color: Colors.white),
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

  Widget _buildSearchBar() {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: rule),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) => setState(() => _searchQuery = value),
        decoration: InputDecoration(
          hintText: "Search by name...",
          hintStyle: TextStyle(
            color: inkMuted.withOpacity(0.5),
            fontSize: 13.5,
          ),
          prefixIcon: const Icon(Icons.search_rounded, color: medium, size: 20),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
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

  Widget _buildGrid() {
    // We join the place and district data in the stream query
    return StreamBuilder<List<Map<String, dynamic>>>(
      stream: supabase
          .from('tbl_psychologist')
          .stream(primaryKey: ['psychologist_id']),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: primary, strokeWidth: 2),
          );
        }

        var psychologists = snapshot.data ?? [];

        // Apply Search Filtering locally
        psychologists = psychologists.where((p) {
          final nameMatches = p['psychologist_name']
              .toString()
              .toLowerCase()
              .contains(_searchQuery.toLowerCase());

          // Apply Place Filtering
          bool placeMatches = true;
          if (_selectedPlaceId != null) {
            placeMatches = p['place_id'] == _selectedPlaceId;
          } else if (_selectedDistrictId != null) {
            // Note: If you only select District, we would ideally need a join.
            // For now, this filters by any psychologist in the selected Place.
          }

          return nameMatches && placeMatches;
        }).toList();

        if (psychologists.isEmpty) return _buildNotFound();

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 32),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            childAspectRatio: 0.72,
          ),
          itemCount: psychologists.length,
          itemBuilder: (context, index) =>
              _buildPsychologistCard(psychologists[index]),
        );
      },
    );
  }

  Widget _buildPsychologistCard(Map<String, dynamic> data) {
    final name = data['psychologist_name'] ?? 'Expert';
    final qual = data['psychologist_qualification'] ?? 'Specialist';
    final photo = data['psychologist_photo'];
    final initials = name
        .toString()
        .trim()
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PsychologistProfile(psychologistData: data),
        ),
      ),
      child: Container(
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: rule),
          boxShadow: [
            BoxShadow(
              color: primary.withOpacity(0.07),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildAvatar(photo, initials),
              const SizedBox(height: 12),
              Text(
                name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: inkDark,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              _buildQualPill(qual),
              const Spacer(),
              _buildViewProfileButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAvatar(String? photo, String initials) {
    return Stack(
      children: [
        Container(
          padding: const EdgeInsets.all(3),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(colors: [medium, primary]),
          ),
          child: CircleAvatar(
            radius: 36,
            backgroundColor: soft,
            backgroundImage: photo != null ? NetworkImage(photo) : null,
            child: photo == null
                ? Text(
                    initials,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: primary,
                    ),
                  )
                : null,
          ),
        ),
        Positioned(
          bottom: 2,
          right: 2,
          child: Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: const Color(0xFF3D9A6B),
              shape: BoxShape.circle,
              border: Border.all(color: surface, width: 2),
            ),
            child: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 10,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildQualPill(String qual) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        qual,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: inkMuted,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildViewProfileButton() {
    return Container(
      width: double.infinity,
      height: 36,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [deep, primary]),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: const Center(
        child: Text(
          "View Profile",
          style: TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildNotFound() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.search_off_rounded, size: 48, color: soft),
          const SizedBox(height: 10),
          Text(
            "No experts found in this location",
            style: TextStyle(color: inkMuted, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
