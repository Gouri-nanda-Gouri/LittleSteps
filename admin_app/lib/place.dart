import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:admin_app/theme_provider.dart';

class Place extends StatefulWidget {
  const Place({super.key});

  @override
  State<Place> createState() => _PlaceState();
}

class _PlaceState extends State<Place> with AdminThemeMixin {
  final _supabase = Supabase.instance.client;
  final TextEditingController _placeController = TextEditingController();

  List<Map<String, dynamic>> placeData = [];
  List<Map<String, dynamic>> districtData = [];
  bool isLoading = true;
  dynamic _selectedDistrict;
  int eid = 0;

  AdminTheme get t => AdminTheme.instance;

  static const _accent = AdminTheme.accent;
  static const _green = AdminTheme.green;
  static const _red = AdminTheme.red;

  @override
  void initState() {
    super.initState();
    _fetchInitialData();
  }

  @override
  void dispose() {
    _placeController.dispose();
    super.dispose();
  }

  // ── DB operations ──────────────────────────────────────────────
  Future<void> _fetchInitialData() async {
    setState(() => isLoading = true);
    await _fetchDistricts();
    await _fetchPlaces();
    if (mounted) setState(() => isLoading = false);
  }

  Future<void> _fetchDistricts() async {
    try {
      final response = await _supabase
          .from('tbl_district')
          .select()
          .order('district_name');
      if (mounted)
        setState(
          () => districtData = List<Map<String, dynamic>>.from(response),
        );
    } catch (e) {
      if (mounted) _showSnack('District fetch failed: $e', _red);
    }
  }

  Future<void> _fetchPlaces() async {
    try {
      final data = await _supabase
          .from('tbl_place')
          .select('*, tbl_district(district_name)')
          .order('place_id');
      if (mounted)
        setState(() => placeData = List<Map<String, dynamic>>.from(data));
    } catch (e) {
      if (mounted) _showSnack('Fetch failed: $e', _red);
    }
  }

  Future<void> insert() async {
    if (_placeController.text.trim().isEmpty || _selectedDistrict == null) {
      _showSnack('Please fill all fields', _red);
      return;
    }
    try {
      await _supabase.from('tbl_place').insert({
        'place_name': _placeController.text.trim(),
        'district_id': _selectedDistrict,
      });
      if (mounted) _showSnack('Place added successfully', _green);
      _placeController.clear();
      setState(() => _selectedDistrict = null);
      _fetchPlaces();
    } catch (e) {
      if (mounted) _showSnack('Insert failed: $e', _red);
    }
  }

  Future<void> _delPlace(int id) async {
    final confirm = await _confirmDelete();
    if (confirm != true) return;
    try {
      await _supabase.from('tbl_place').delete().eq('place_id', id);
      if (mounted) _showSnack('Deleted successfully', _green);
      _fetchPlaces();
    } catch (e) {
      if (mounted) _showSnack('Delete failed: $e', _red);
    }
  }

  Future<void> _editPlace(int id) async {
    try {
      await _supabase
          .from('tbl_place')
          .update({
            'place_name': _placeController.text.trim(),
            'district_id': _selectedDistrict,
          })
          .eq('place_id', id);
      if (mounted) _showSnack('Updated successfully', _green);
      _placeController.clear();
      setState(() => _selectedDistrict = null);
      _fetchPlaces();
    } catch (e) {
      if (mounted) _showSnack('Update failed: $e', _red);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────
  void _showSnack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  Future<bool?> _confirmDelete() => showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      backgroundColor: t.surfaceAlt,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Delete Place',
        style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
      ),
      content: Text(
        'Are you sure you want to delete this place?',
        style: TextStyle(color: t.sub),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text('Cancel', style: TextStyle(color: t.sub)),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: ElevatedButton.styleFrom(
            backgroundColor: _red,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: const Text('Delete'),
        ),
      ],
    ),
  );

  InputDecoration _fieldDecoration(String label) => InputDecoration(
    labelText: label,
    labelStyle: TextStyle(color: t.sub),
    filled: true,
    fillColor: t.surfaceAlt,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: t.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: t.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: _accent, width: 1.5),
    ),
    contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
  );

  void _showEditDialog() {
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          backgroundColor: t.surfaceAlt,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(Icons.edit_rounded, color: _accent, size: 20),
              const SizedBox(width: 10),
              Text(
                'Edit Place',
                style: TextStyle(
                  color: t.text,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 400,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<dynamic>(
                  value: _selectedDistrict,
                  dropdownColor: t.surfaceAlt,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: _fieldDecoration('District'),
                  items: districtData
                      .map(
                        (d) => DropdownMenuItem(
                          value: d['district_id'],
                          child: Text(
                            d['district_name'] ?? 'Unknown',
                            style: TextStyle(color: t.text),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    setDialogState(() => _selectedDistrict = val);
                    setState(() => _selectedDistrict = val);
                  },
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _placeController,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: _fieldDecoration('Place Name'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: t.sub)),
            ),
            ElevatedButton(
              onPressed: () {
                _editPlace(eid);
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: t.bg,
      body: Column(
        children: [
          _buildHeader(),
          _buildInputSection(),
          Expanded(child: _buildTableSection()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
      decoration: BoxDecoration(
        color: t.surface,
        border: Border(bottom: BorderSide(color: t.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _green.withOpacity(0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _green.withOpacity(0.25)),
            ),
            child: const Icon(Icons.place_rounded, color: _green, size: 22),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Places',
                style: TextStyle(
                  color: t.text,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Add and manage place records by district',
                style: TextStyle(color: t.sub, fontSize: 13),
              ),
            ],
          ),
          const Spacer(),
          if (!isLoading)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: t.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.list_alt_rounded, color: t.sub, size: 15),
                  const SizedBox(width: 6),
                  Text(
                    '${placeData.length} Total',
                    style: TextStyle(color: t.sub, fontSize: 13),
                  ),
                ],
              ),
            ),
          const SizedBox(width: 12),
          IconButton(
            onPressed: _fetchInitialData,
            icon: Icon(Icons.refresh_rounded, color: t.sub, size: 20),
            style: IconButton.styleFrom(
              backgroundColor: t.surfaceAlt,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: t.border),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputSection() {
    return Container(
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add New Place',
            style: TextStyle(
              color: t.text,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<dynamic>(
                  value: _selectedDistrict,
                  dropdownColor: t.surfaceAlt,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: _fieldDecoration('Select District'),
                  items: districtData
                      .map(
                        (d) => DropdownMenuItem(
                          value: d['district_id'],
                          child: Text(
                            d['district_name'] ?? 'Unknown',
                            style: TextStyle(color: t.text),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() => _selectedDistrict = val),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextField(
                  controller: _placeController,
                  style: TextStyle(color: t.text, fontSize: 14),
                  decoration: _fieldDecoration('Place Name').copyWith(
                    prefixIcon: Icon(
                      Icons.place_outlined,
                      color: t.sub,
                      size: 18,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              ElevatedButton.icon(
                onPressed: insert,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Add Place',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTableSection() {
    if (isLoading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _green, strokeWidth: 2.5),
            const SizedBox(height: 16),
            Text(
              'Loading places...',
              style: TextStyle(color: t.sub, fontSize: 14),
            ),
          ],
        ),
      );
    }
    if (placeData.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place_outlined, color: t.sub.withOpacity(0.3), size: 48),
            const SizedBox(height: 16),
            Text(
              'No places found',
              style: TextStyle(
                color: t.sub,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add a place using the form above.',
              style: TextStyle(color: t.sub.withOpacity(0.5), fontSize: 13),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: Container(
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: t.surfaceAlt,
                border: Border(bottom: BorderSide(color: t.border)),
              ),
              child: Row(
                children: [
                  _hCell('Sl No', flex: 1),
                  _hCell('District', flex: 3),
                  _hCell('Place', flex: 3),
                  _hCell('Actions', flex: 2, align: TextAlign.center),
                ],
              ),
            ),
            Expanded(
              child: ListView.separated(
                itemCount: placeData.length,
                separatorBuilder: (_, __) =>
                    Divider(height: 1, color: t.border),
                itemBuilder: (_, i) {
                  final item = placeData[i];
                  final districtName =
                      item['tbl_district']?['district_name'] ?? 'N/A';
                  return InkWell(
                    hoverColor: t.text.withOpacity(0.02),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 1,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: _green.withOpacity(0.10),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: _green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _accent.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    districtName,
                                    style: const TextStyle(
                                      color: _accent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Text(
                              item['place_name'] ?? '',
                              style: TextStyle(
                                color: t.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _IconBtn(
                                  icon: Icons.edit_rounded,
                                  color: _accent,
                                  tooltip: 'Edit',
                                  onTap: () {
                                    setState(() {
                                      eid = item['place_id'];
                                      _placeController.text =
                                          item['place_name'] ?? '';
                                      _selectedDistrict = item['district_id'];
                                    });
                                    _showEditDialog();
                                  },
                                ),
                                const SizedBox(width: 8),
                                _IconBtn(
                                  icon: Icons.delete_outline_rounded,
                                  color: _red,
                                  tooltip: 'Delete',
                                  onTap: () => _delPlace(item['place_id']),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hCell(
    String text, {
    int flex = 1,
    TextAlign align = TextAlign.left,
  }) => Expanded(
    flex: flex,
    child: Text(
      text.toUpperCase(),
      textAlign: align,
      style: TextStyle(
        color: t.sub.withOpacity(0.6),
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;
  const _IconBtn({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.10),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: color.withOpacity(0.25)),
        ),
        child: Icon(icon, color: color, size: 16),
      ),
    ),
  );
}
