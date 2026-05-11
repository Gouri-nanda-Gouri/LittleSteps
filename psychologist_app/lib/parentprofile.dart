import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'childprofile.dart';

class Parentprofile extends StatefulWidget {
  final String parentId;

  const Parentprofile({super.key, required this.parentId});

  @override
  State<Parentprofile> createState() => _ParentprofileState();
}

class _ParentprofileState extends State<Parentprofile> {
  final SupabaseClient supabase = Supabase.instance.client;

  Map<String, dynamic>? parentData;
  List<Map<String, dynamic>> childrenList = [];
  bool _isLoading = true;

  final Color primaryPurple = const Color.fromRGBO(61, 14, 86, 1);

  @override
  void initState() {
    super.initState();
    _fetchFullProfile();
  }

  int calculateAge(String dobString) {
    try {
      DateTime dob = DateTime.parse(dobString);
      DateTime today = DateTime.now();
      int age = today.year - dob.year;
      if (today.month < dob.month ||
          (today.month == dob.month && today.day < dob.day)) {
        age--;
      }
      return age;
    } catch (e) {
      return 0;
    }
  }

  Future<void> _fetchFullProfile() async {
    setState(() => _isLoading = true);
    try {
      final parentResponse = await supabase
          .from('tbl_parent')
          .select()
          .eq('parent_id', widget.parentId)
          .single();

      final List<dynamic> childrenResponse = await supabase
          .from('tbl_child')
          .select()
          .eq('parent_id', widget.parentId);

      setState(() {
        parentData = parentResponse;
        childrenList = List<Map<String, dynamic>>.from(childrenResponse);
        _isLoading = false;
      });
    } catch (e) {
      debugPrint("Error: $e");
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: const Text(
          "Family Profile",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: primaryPurple,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator(color: primaryPurple))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildParentInfoCard(),
                  const SizedBox(height: 30),
                  const Padding(
                    padding: EdgeInsets.only(left: 5),
                    child: Text(
                      "Linked Children",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 15),
                  childrenList.isEmpty
                      ? const Center(child: Text("No children records found."))
                      : ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: childrenList.length,
                          itemBuilder: (context, index) {
                            final child = childrenList[index];
                            final age = child['child_dob'] != null
                                ? calculateAge(child['child_dob'])
                                : "N/A";

                            return Card(
                              elevation: 0,
                              margin: const EdgeInsets.only(bottom: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(15),
                                side: BorderSide(color: Colors.grey.shade200),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 8,
                                ),
                                leading: CircleAvatar(
                                  backgroundColor: primaryPurple.withOpacity(
                                    0.1,
                                  ),
                                  child: Icon(
                                    Icons.child_care,
                                    color: primaryPurple,
                                  ),
                                ),
                                title: Text(
                                  child['child_name'] ?? "Unknown",
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text("Age: $age years"),
                                trailing: const Icon(
                                  Icons.arrow_forward_ios,
                                  size: 14,
                                ),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => Childprofile(
                                        childId: child['child_id'] ?? 0,
                                        childName: child['child_name'],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                        ),
                ],
              ),
            ),
    );
  }

  Widget _buildParentInfoCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 45,
            backgroundColor: primaryPurple.withOpacity(0.1),
            backgroundImage: parentData!['parent_photo'] != null
                ? NetworkImage(parentData!['parent_photo'])
                : null,
            child: parentData!['parent_photo'] == null
                ? Icon(Icons.person, size: 40, color: primaryPurple)
                : null,
          ),
          const SizedBox(height: 15),
          Text(
            parentData!['parent_name'] ?? "Parent Name",
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const Divider(height: 30),
          _buildInfoRow(
            Icons.email_outlined,
            parentData!['parent_email'] ?? "N/A",
          ),
          const SizedBox(height: 10),
          _buildInfoRow(
            Icons.phone_android_outlined,
            parentData!['parent_contact'] ?? "N/A",
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: Colors.grey),
        const SizedBox(width: 10),
        Text(text, style: const TextStyle(fontSize: 15, color: Colors.black87)),
      ],
    );
  }
}
