import 'dart:io';
import 'package:flutter/material.dart';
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

class Editprofile extends StatefulWidget {
  const Editprofile({super.key});

  @override
  State<Editprofile> createState() => _EditprofileState();
}

class _EditprofileState extends State<Editprofile> {
  final SupabaseClient supabase = Supabase.instance.client;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _contactController = TextEditingController();
  final TextEditingController _qualificationController =
      TextEditingController();
  final TextEditingController _experienceController = TextEditingController();

  String? _imageUrl;
  bool _isLoading = true;
  bool _isUpdating = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _contactController.dispose();
    _qualificationController.dispose();
    _experienceController.dispose();
    super.dispose();
  }

  // ── Photo Upload ───────────────────────────────────────────────────────────

  Future<void> _pickAndUploadImage() async {
    final picker = ImagePicker();
    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 50,
    );
    if (image == null) return;

    setState(() => _isUpdating = true);
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final file = File(image.path);
      final fileName = 'profile_${user.id}.jpg';
      final path = 'profile_pics/$fileName';

      await supabase.storage
          .from('User')
          .upload(path, file, fileOptions: const FileOptions(upsert: true));

      final String publicUrl = supabase.storage.from('User').getPublicUrl(path);

      await supabase
          .from('tbl_psychologist')
          .update({'psychologist_photo': publicUrl})
          .eq('psychologist_id', user.id);

      setState(() {
        _imageUrl = "$publicUrl?t=${DateTime.now().millisecondsSinceEpoch}";
      });

      if (mounted) _showSnackBar("Photo updated successfully!");
    } catch (e) {
      debugPrint("Upload error: $e");
      if (mounted) _showSnackBar("Upload failed: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  // ── Load Data ──────────────────────────────────────────────────────────────

  Future<void> _loadCurrentData() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) return;

      final data = await supabase
          .from('tbl_psychologist')
          .select()
          .eq('psychologist_id', user.id)
          .single();

      setState(() {
        _nameController.text = data['psychologist_name'] ?? '';
        _emailController.text = data['psychologist_email'] ?? '';
        _contactController.text = data['psychologist_contact'] ?? '';
        _qualificationController.text =
            data['psychologist_qualification'] ?? '';
        _experienceController.text = data['psychologist_experience'] ?? '';

        final rawUrl = data['psychologist_photo'];
        if (rawUrl != null && rawUrl.isNotEmpty) {
          _imageUrl = "$rawUrl?t=${DateTime.now().millisecondsSinceEpoch}";
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
    }
  }

  // ── Update Profile ─────────────────────────────────────────────────────────

  Future<void> _updateProfile() async {
    setState(() => _isUpdating = true);
    try {
      final user = supabase.auth.currentUser;
      await supabase
          .from('tbl_psychologist')
          .update({
            'psychologist_name': _nameController.text.trim(),
            'psychologist_email': _emailController.text.trim(),
            'psychologist_contact': _contactController.text.trim(),
            'psychologist_qualification': _qualificationController.text.trim(),
            'psychologist_experience': _experienceController.text.trim(),
          })
          .eq('psychologist_id', user!.id);

      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) _showSnackBar("Update failed: $e", isError: true);
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.background,
      appBar: _buildAppBar(),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: _T.primary))
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildPhotoSection(),
                  const SizedBox(height: 28),
                  _buildSectionCard(
                    label: "Personal Info",
                    icon: Icons.person_outline_rounded,
                    fields: [
                      _FieldConfig(
                        _nameController,
                        "Full Name",
                        Icons.badge_outlined,
                        TextInputType.text,
                      ),
                      _FieldConfig(
                        _emailController,
                        "Email",
                        Icons.email_outlined,
                        TextInputType.emailAddress,
                      ),
                      _FieldConfig(
                        _contactController,
                        "Contact",
                        Icons.phone_outlined,
                        TextInputType.phone,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    label: "Professional Info",
                    icon: Icons.school_outlined,
                    fields: [
                      _FieldConfig(
                        _qualificationController,
                        "Qualifications",
                        Icons.workspace_premium_outlined,
                        TextInputType.text,
                      ),
                      _FieldConfig(
                        _experienceController,
                        "Years of Experience",
                        Icons.work_history_outlined,
                        TextInputType.number,
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  _buildSaveButton(),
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
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: _T.inkDark,
          size: 18,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      title: Text(
        "Edit Profile",
        style: TextStyle(
          color: _T.inkDark,
          fontWeight: FontWeight.w800,
          fontSize: 17,
          letterSpacing: -0.3,
        ),
      ),
      centerTitle: true,
    );
  }

  // ── Photo Section ──────────────────────────────────────────────────────────

  Widget _buildPhotoSection() {
    final hasPhoto = _imageUrl != null && _imageUrl!.isNotEmpty;

    return Center(
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              // Gradient ring
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    colors: [_T.medium, _T.primary],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: _T.primary.withOpacity(0.3),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 56,
                  backgroundColor: _T.soft,
                  backgroundImage: hasPhoto ? NetworkImage(_imageUrl!) : null,
                  child: !hasPhoto
                      ? Icon(
                          Icons.psychology_rounded,
                          size: 48,
                          color: _T.primary,
                        )
                      : null,
                ),
              ),
              // Camera button
              Positioned(
                bottom: 2,
                right: 2,
                child: GestureDetector(
                  onTap: _isUpdating ? null : _pickAndUploadImage,
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_T.primary, _T.medium],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(color: _T.background, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: _T.primary.withOpacity(0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: _isUpdating
                        ? const Padding(
                            padding: EdgeInsets.all(8),
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            "Tap camera to update photo",
            style: TextStyle(
              color: _T.inkMuted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ── Section Card ───────────────────────────────────────────────────────────

  Widget _buildSectionCard({
    required String label,
    required IconData icon,
    required List<_FieldConfig> fields,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _T.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _T.rule),
        boxShadow: [
          BoxShadow(
            color: _T.soft.withOpacity(0.35),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section header
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: _T.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: _T.primary, size: 16),
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: _T.inkDark,
                    letterSpacing: -0.1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Divider(color: _T.rule, height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
            child: Column(children: fields.map((f) => _buildField(f)).toList()),
          ),
        ],
      ),
    );
  }

  // ── Field ──────────────────────────────────────────────────────────────────

  Widget _buildField(_FieldConfig f) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Focus(
        child: Builder(
          builder: (ctx) {
            final isFocused = Focus.of(ctx).hasFocus;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: isFocused ? _T.primary.withOpacity(0.05) : _T.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isFocused ? _T.primary.withOpacity(0.4) : _T.rule,
                  width: isFocused ? 1.5 : 1,
                ),
              ),
              child: TextField(
                controller: f.controller,
                keyboardType: f.type,
                style: TextStyle(
                  color: _T.inkDark,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: f.label,
                  labelStyle: TextStyle(
                    color: _T.inkMuted,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(
                      f.icon,
                      color: isFocused ? _T.primary : _T.medium,
                      size: 18,
                    ),
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  floatingLabelBehavior: FloatingLabelBehavior.auto,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Save Button ────────────────────────────────────────────────────────────

  Widget _buildSaveButton() {
    return GestureDetector(
      onTap: _isUpdating ? null : _updateProfile,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: double.infinity,
        height: 56,
        decoration: BoxDecoration(
          gradient: _isUpdating
              ? null
              : const LinearGradient(
                  colors: [_T.deep, _T.primary],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
          color: _isUpdating ? _T.soft : null,
          borderRadius: BorderRadius.circular(18),
          boxShadow: _isUpdating
              ? []
              : [
                  BoxShadow(
                    color: _T.primary.withOpacity(0.4),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        child: Center(
          child: _isUpdating
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    color: _T.primary,
                    strokeWidth: 2.5,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.check_rounded, color: Colors.white, size: 18),
                    SizedBox(width: 8),
                    Text(
                      "Save Changes",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : Icons.check_circle_outline_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: const TextStyle(fontSize: 13)),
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
}

// ── Field config helper ────────────────────────────────────────────────────────
class _FieldConfig {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType type;

  const _FieldConfig(this.controller, this.label, this.icon, this.type);
}
