import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'dart:ui';
import 'enroll.dart';
import 'verify.dart';
import 'theme_utils.dart';

class AppShell extends StatelessWidget {
  const AppShell({super.key});
  @override
  Widget build(BuildContext context) {
    final nav = Get.put(NavController());
    return Obx(() {
      return BackgroundScaffold(
        body: IndexedStack(
          index: nav.index.value,
          children: const [
            DashboardPage(),
            Enroll(),
            Verify(),
            StaffsPage(),
          ],
        ),
        bottomNavigationBar: _GlassyBottomBar(
          currentIndex: nav.index.value,
          onTap: nav.changeIndex,
        ),
      );
    });
  }
}

class NavController extends GetxController {
  final RxInt index = 0.obs;
  void changeIndex(int i) => index.value = i;
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100), // Extra bottom padding for nav bar
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Hello, Admin",
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    "Welcome back to dashboard",
                    style: TextStyle(
                      fontSize: 14,
                      color: subTextColor,
                    ),
                  ),
                ],
              ),
              GestureDetector(
                onTap: () => _showThemeSettings(context),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
                    border: Border.all(
                      color: isDark ? Colors.white.withOpacity(0.2) : Colors.black.withOpacity(0.1),
                    ),
                  ),
                  child: Icon(Icons.person, color: AppTheme.accentColor, size: 28),
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),

          // Stats Cards
          Row(
            children: [
              Expanded(
                child: _buildStatCard(
                  context,
                  title: "Success",
                  value: "98%",
                  color: Colors.greenAccent,
                  icon: Icons.check_circle_outline,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: _buildStatCard(
                  context,
                  title: "Mismatch",
                  value: "0%",
                  color: Colors.orangeAccent,
                  icon: Icons.warning_amber_rounded,
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: _buildStatCard(
                  context,
                  title: "Failed",
                  value: "2%",
                  color: Colors.redAccent,
                  icon: Icons.error_outline_rounded,
                ),
              ),
            ],
          ),

          const SizedBox(height: 30),

          // Weekly Attendance Chart
          Text(
            "Weekly Attendance",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 15),
          GlassContainer(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildBar(context, "Mon", 0.8),
                    _buildBar(context, "Tue", 0.6),
                    _buildBar(context, "Wed", 0.9),
                    _buildBar(context, "Thu", 0.7),
                    _buildBar(context, "Fri", 0.85),
                    _buildBar(context, "Sat", 0.4),
                    _buildBar(context, "Sun", 0.2),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 30),

          // Quick Actions
          Text(
            "Quick Actions",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: textColor,
            ),
          ),
          const SizedBox(height: 15),
          _buildQuickAction(
            context,
            title: "Enroll New Staff",
            subtitle: "Register face data",
            icon: Icons.person_add_rounded,
            onTap: () => Get.find<NavController>().changeIndex(1),
          ),
          const SizedBox(height: 15),
          _buildQuickAction(
            context,
            title: "Verify Attendance",
            subtitle: "Scan face to mark",
            icon: Icons.face_rounded,
            onTap: () => Get.find<NavController>().changeIndex(2),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(BuildContext context, {required String title, required String value, required Color color, required IconData icon}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassContainer(
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 10),
      child: Column(
        children: [
          Icon(icon, color: color, size: 30),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : AppTheme.darkText,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            title,
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white60 : Colors.black54,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBar(BuildContext context, String day, double pct) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      children: [
        Container(
          width: 12,
          height: 150 * pct,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppTheme.accentColor.withOpacity(0.5), AppTheme.accentColor],
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          day,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white60 : Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickAction(BuildContext context, {required String title, required String subtitle, required IconData icon, required VoidCallback onTap}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassContainer(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.accentColor.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppTheme.accentColor, size: 24),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : AppTheme.darkText,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios_rounded, color: isDark ? Colors.white30 : Colors.black26, size: 16),
        ],
      ),
    );
  }

  void _showThemeSettings(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return GlassContainer(
          margin: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                "Theme Settings",
                style: TextStyle(
                  fontSize: 20, 
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppTheme.darkText,
                ),
              ),
              const SizedBox(height: 20),
              ListTile(
                leading: const Icon(Icons.dark_mode_rounded, color: Colors.blue),
                title: Text("Dark Mode", style: TextStyle(color: isDark ? Colors.white : AppTheme.darkText)),
                trailing: Radio(
                  value: ThemeMode.dark,
                  groupValue: Get.isDarkMode ? ThemeMode.dark : ThemeMode.light,
                  onChanged: (val) {
                    Get.changeThemeMode(ThemeMode.dark);
                    Get.back();
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.light_mode_rounded, color: Colors.orange),
                title: Text("Light Mode", style: TextStyle(color: isDark ? Colors.white : AppTheme.darkText)),
                trailing: Radio(
                  value: ThemeMode.light,
                  groupValue: Get.isDarkMode ? ThemeMode.dark : ThemeMode.light,
                  onChanged: (val) {
                    Get.changeThemeMode(ThemeMode.light);
                    Get.back();
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class Staff {
  final String id;
  final String name;
  Staff({required this.id, required this.name});
}

class StaffController extends GetxController {
  final RxList<Staff> staffs = <Staff>[].obs;
  void add(String id, String name) {
    if (id.isNotEmpty && name.isNotEmpty) {
      staffs.add(Staff(id: id.trim(), name: name.trim()));
    }
  }
  void remove(Staff s) {
    staffs.remove(s);
  }
}

class StaffsPage extends StatefulWidget {
  const StaffsPage({super.key});
  @override
  State<StaffsPage> createState() => _StaffsPageState();
}

class _StaffsPageState extends State<StaffsPage> {
  final staffCtrl = Get.put(StaffController());
  final idCtrl = TextEditingController();
  final nameCtrl = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppTheme.darkText;
    final hintColor = isDark ? Colors.white70 : Colors.black54;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 80, 24, 100), // Top padding for AppBar space
      child: Column(
        children: [
          Text(
            "Staff Management",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: textColor),
          ),
          const SizedBox(height: 20),
          GlassContainer(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                TextField(
                  controller: idCtrl,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: "Staff ID",
                    labelStyle: TextStyle(color: hintColor),
                    prefixIcon: Icon(Icons.badge, color: hintColor),
                    filled: true,
                    fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
                    ),
                    focusedBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide(color: AppTheme.accentColor),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  style: TextStyle(color: textColor),
                  decoration: InputDecoration(
                    labelText: "Full Name",
                    labelStyle: TextStyle(color: hintColor),
                    prefixIcon: Icon(Icons.person, color: hintColor),
                    filled: true,
                    fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.1)),
                    ),
                    focusedBorder: const OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide(color: AppTheme.accentColor),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () {
                    staffCtrl.add(idCtrl.text, nameCtrl.text);
                    idCtrl.clear();
                    nameCtrl.clear();
                  },
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      gradient: AppTheme.buttonGradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentColor.withOpacity(0.4),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Text(
                        "Add Staff",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Obx(() {
            return Column(
              children: staffCtrl.staffs.map((s) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: GlassContainer(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.person, color: AppTheme.accentColor),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.name, style: TextStyle(color: textColor, fontSize: 16, fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              Text("ID: ${s.id}", style: TextStyle(color: hintColor, fontSize: 13)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Get.to(() => Enroll(initialStaffId: s.id, initialName: s.name));
                          },
                          child: const Text("Enroll", style: TextStyle(color: AppTheme.accentColor)),
                        ),
                        IconButton(
                          onPressed: () => staffCtrl.remove(s),
                          icon: Icon(Icons.delete_outline, color: hintColor),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }
}

class _GlassyBottomBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _GlassyBottomBar({required this.currentIndex, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.08) : Colors.white.withOpacity(0.7),
            border: Border(top: BorderSide(color: isDark ? Colors.white.withOpacity(0.15) : Colors.black.withOpacity(0.05))),
          ),
          child: BottomNavigationBar(
            currentIndex: currentIndex,
            onTap: onTap,
            type: BottomNavigationBarType.fixed,
            backgroundColor: Colors.transparent,
            selectedItemColor: AppTheme.accentColor,
            unselectedItemColor: isDark ? Colors.white60 : Colors.black54,
            showUnselectedLabels: true,
            items: const [
              BottomNavigationBarItem(icon: Icon(Icons.home_rounded), label: "Home"),
              BottomNavigationBarItem(icon: Icon(Icons.person_add_rounded), label: "Enroll"),
              BottomNavigationBarItem(icon: Icon(Icons.verified_user_rounded), label: "Verify"),
              BottomNavigationBarItem(icon: Icon(Icons.group_rounded), label: "Staffs"),
            ],
          ),
        ),
      ),
    );
  }
}
