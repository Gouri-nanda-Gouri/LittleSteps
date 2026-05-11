import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:parent_app/childprofile.dart';

class Editchild extends StatefulWidget {
  final Map<String, dynamic> childData;
  const Editchild({super.key, required this.childData});

  @override
  State<Editchild> createState() => _EditchildState();
}

class _EditchildState extends State<Editchild>
    with SingleTickerProviderStateMixin {
  final SupabaseClient supabase = Supabase.instance.client;

  late TextEditingController _nameController;
  late TextEditingController _dobController;
  late TextEditingController _notesController;

  String? _selectedGender;

  // --- New Logic for Multiple Documents ---
  List<String> _existingDocUrls = []; // Files already on server
  List<PlatformFile> _newFiles = []; // Newly picked local files
  List<String> _urlsToDelete = []; // Tracks what to delete from Storage on save

  bool _isLoading = false;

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
  static const Color success = Color(0xFF4CAF50);

  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.childData['child_name'],
    );
    _dobController = TextEditingController(text: widget.childData['child_dob']);
    _notesController = TextEditingController(
      text: widget.childData['child_notes'],
    );

    // Parse existing docs from comma separated string
    String? docs = widget.childData['child_docs'];
    if (docs != null && docs.isNotEmpty) {
      _existingDocUrls = docs.split(',').where((s) => s.isNotEmpty).toList();
    }

    final existing = widget.childData['child_gender']?.toString();
    if (existing != null && ['Male', 'Female', 'Other'].contains(existing)) {
      _selectedGender = existing;
    }

    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animController, curve: Curves.easeOut));
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _nameController.dispose();
    _dobController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'png', 'doc', 'docx'],
      allowMultiple: true,
    );

    if (result != null) {
      setState(() => _newFiles.addAll(result.files));
    }
  }

  Future<void> _selectDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dobController.text) ?? DateTime.now(),
      firstDate: DateTime(1995),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: primary,
            onPrimary: Colors.white,
            onSurface: inkDark,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() {
        _dobController.text =
            "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      });
    }
  }

  // Helper to extract bucket path from a Public URL
  String _extractPathFromUrl(String url) {
    Uri uri = Uri.parse(url);
    // Usually: .../storage/v1/object/public/child_docs/USER_ID/FILENAME
    // We need: USER_ID/FILENAME
    List<String> segments = uri.pathSegments;
    int index = segments.indexOf('child_docs');
    if (index != -1 && index + 1 < segments.length) {
      return segments.sublist(index + 1).join('/');
    }
    return segments.last;
  }

  Future<void> _updateChild() async {
    if (_nameController.text.isEmpty || _dobController.text.isEmpty) {
      _showSnackBar("Name and Date of Birth are required", isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final user = supabase.auth.currentUser;
      if (user == null) throw Exception("User not authenticated");

      List<String> finalUrls = List.from(_existingDocUrls);

      // 1. Upload NEW files
      for (var pickedFile in _newFiles) {
        if (pickedFile.path != null) {
          final file = File(pickedFile.path!);
          final fileName =
              '${DateTime.now().millisecondsSinceEpoch}_${pickedFile.name}';
          final path = 'child_docs/${user.id}/$fileName';

          await supabase.storage.from('child_docs').upload(path, file);
          final publicUrl = supabase.storage
              .from('child_docs')
              .getPublicUrl(path);
          finalUrls.add(publicUrl);
        }
      }

      final updatedData = {
        'child_id': widget.childData['child_id'],
        'parent_id': widget.childData['parent_id'],
        'child_name': _nameController.text.trim(),
        'child_gender': _selectedGender ?? widget.childData['child_gender'],
        'child_dob': _dobController.text,
        'child_notes': _notesController.text.trim(),
        'child_docs': finalUrls.join(','),
      };

      // 2. Update Database
      await supabase
          .from('tbl_child')
          .update(updatedData)
          .eq('child_id', widget.childData['child_id']);

      // 3. Clean up deleted files from Storage
      if (_urlsToDelete.isNotEmpty) {
        final List<String> pathsToDelete = _urlsToDelete
            .map((u) => _extractPathFromUrl(u))
            .toList();
        await supabase.storage.from('child_docs').remove(pathsToDelete);
      }

      if (mounted) {
        _showSnackBar("Profile updated successfully!");
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (_) => Childprofile(childData: updatedData),
          ),
          (route) => route.isFirst,
        );
      }
    } catch (e) {
      if (mounted) _showSnackBar("Error: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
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
        backgroundColor: isError ? const Color(0xFF9B3A5A) : primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.childData['child_name'] ?? 'Child';
    final initials = name
        .toString()
        .trim()
        .split(' ')
        .map((e) => e.isNotEmpty ? e[0] : '')
        .take(2)
        .join()
        .toUpperCase();

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        elevation: 0,
        leading: _buildBackButton(),
        title: Text(
          "Edit Profile",
          style: GoogleFonts.playfairDisplay(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: inkDark,
          ),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnim,
        child: SlideTransition(
          position: _slideAnim,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 22),
            child: Column(
              children: [
                const SizedBox(height: 12),
                _buildIdentityCard(initials, name),
                const SizedBox(height: 32),
                _buildSectionRule("EDIT DETAILS"),
                const SizedBox(height: 20),
                _buildFormCard(),
                const SizedBox(height: 32),
                _buildSaveButton(),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBackButton() {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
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
    );
  }

  Widget _buildIdentityCard(String initials, String name) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: rule),
        boxShadow: [
          BoxShadow(
            color: primary.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [medium, primary]),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Center(
              child: Text(
                initials,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: surface,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: inkDark,
                  ),
                ),
                const Text(
                  "Update child's details and medical records",
                  style: TextStyle(fontSize: 12, color: inkMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: rule),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel("Full Name"),
          _buildTextField(
            controller: _nameController,
            hint: "Full name",
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 20),
          _fieldLabel("Gender"),
          _buildGenderSelector(),
          const SizedBox(height: 20),
          _fieldLabel("Date of Birth"),
          GestureDetector(
            onTap: _selectDate,
            child: AbsorbPointer(
              child: _buildTextField(
                controller: _dobController,
                hint: "DOB",
                icon: Icons.calendar_today_outlined,
              ),
            ),
          ),
          const SizedBox(height: 20),
          _fieldLabel("Medical Documents"),
          _buildDocPickerUI(),
          const SizedBox(height: 20),
          _fieldLabel("Health Notes"),
          _buildTextField(
            controller: _notesController,
            hint: "Notes...",
            icon: Icons.notes,
            maxLines: 3,
          ),
        ],
      ),
    );
  }

  Widget _buildDocPickerUI() {
    return Column(
      children: [
        GestureDetector(
          onTap: _pickDocument,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: rule),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.upload_file, color: primary, size: 20),
                SizedBox(width: 12),
                Text(
                  "Add Documents",
                  style: TextStyle(
                    fontSize: 13,
                    color: primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // List Existing files
        ..._existingDocUrls.map(
          (url) => _buildFileTile(
            label: url.split('/').last.split('?').first,
            isNew: false,
            onDelete: () => setState(() {
              _urlsToDelete.add(url);
              _existingDocUrls.remove(url);
            }),
          ),
        ),
        // List Newly picked files
        ..._newFiles.map(
          (file) => _buildFileTile(
            label: file.name,
            isNew: true,
            onDelete: () => setState(() => _newFiles.remove(file)),
          ),
        ),
      ],
    );
  }

  Widget _buildFileTile({
    required String label,
    required bool isNew,
    required VoidCallback onDelete,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: background.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: rule),
      ),
      child: Row(
        children: [
          Icon(
            isNew ? Icons.cloud_upload : Icons.description,
            size: 18,
            color: isNew ? success : medium,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: inkDark),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            onPressed: onDelete,
            icon: const Icon(
              Icons.remove_circle_outline,
              color: Colors.redAccent,
              size: 20,
            ),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  Widget _fieldLabel(String label) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: inkMuted,
      ),
    ),
  );

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    int maxLines = 1,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, color: medium, size: 18),
        filled: true,
        fillColor: background,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: rule),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primary),
        ),
      ),
    );
  }

  Widget _buildGenderSelector() {
    return Row(
      children: ["Male", "Female", "Other"].map((g) {
        bool sel = _selectedGender == g;
        return Expanded(
          child: GestureDetector(
            onTap: () => setState(() => _selectedGender = g),
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: sel ? primary : background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  g,
                  style: TextStyle(
                    color: sel ? Colors.white : inkMuted,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSaveButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _updateChild,
      child: Container(
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [deep, primary]),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: _isLoading
              ? const CircularProgressIndicator(color: Colors.white)
              : Text(
                  "Save Changes",
                  style: GoogleFonts.playfairDisplay(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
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
            letterSpacing: 2,
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(child: Divider(color: rule)),
      ],
    );
  }
}
