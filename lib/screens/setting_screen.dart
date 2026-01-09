import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart' show FirebaseMessaging;
import 'package:flutter/material.dart';
import 'package:safety_app/main.dart';
import 'package:safety_app/screens/admin_screen.dart';
import 'package:safety_app/screens/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool isDarkMode = false;
  bool pushNotifications = true;
  bool locationSharing = true;
  String alertRadius = '1 km';
  bool isAdminUser = false;
  bool showPrivacyPolicy = false;
  bool showTerms = false;

  double alertRadiusKm = 1.0;

  @override
  void initState() {
    super.initState();
    _loadAlertRadius();
  }

  // ======================= DARK MODE TOGGLE =======================
  void _toggleDarkMode(bool value) async {
    setState(() => isDarkMode = value);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isDarkMode', isDarkMode);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(isDarkMode ? '🌙 Dark Mode ON' : '☀️ Light Mode ON'),
        backgroundColor: Colors.blue,
      ),
    );

    SafetyApp.of(context)?.setTheme(isDarkMode ? ThemeMode.dark : ThemeMode.light);
  }

  // ======================= LOAD ALERT RADIUS =======================
  Future<void> _loadAlertRadius() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    if (!doc.exists) return;

    final radiusKm = (doc.data()?['alertRadius'] ?? 1.0) as double;

    setState(() {
      alertRadiusKm = radiusKm;

      if (radiusKm == 0.5) alertRadius = '500 m';
      else if (radiusKm == 1.0) alertRadius = '1 km';
      else if (radiusKm == 2.0) alertRadius = '2 km';
      else if (radiusKm == 5.0) alertRadius = '5 km';
    });
  }

  // ======================= PUSH NOTIFICATIONS =======================
  void _togglePushNotifications(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => pushNotifications = value);
    await prefs.setBool('pushNotifications', pushNotifications);

    if (pushNotifications) {
      await FirebaseMessaging.instance.requestPermission();
      await FirebaseMessaging.instance.subscribeToTopic('allUsers');
    } else {
      await FirebaseMessaging.instance.unsubscribeFromTopic('allUsers');
    }
  }

  void _showAdminDialog() {
    TextEditingController passwordController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('🔐 Admin Access'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Enter admin password to access admin panel'),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: 'Admin password',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (passwordController.text == '1x2x3x4x') {
                setState(() => isAdminUser = true);
                Navigator.pop(context);

                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('✅ Admin access granted!'), backgroundColor: Colors.green),
                );

                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const AdminPanelScreen()),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('❌ Wrong password!'), backgroundColor: Colors.red),
                );
              }
            },
            child: const Text('Access'),
          ),
        ],
      ),
    );
  }

  Color _containerColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E1E1E) : Colors.white;

  Color _textColor(BuildContext context, {bool subtitle = false}) {
    if (Theme.of(context).brightness == Brightness.dark) {
      return subtitle ? Colors.grey[300]! : Colors.white;
    } else {
      return subtitle ? Colors.grey[600]! : Colors.black;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('Settings'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [

            // Appearance Section
            _buildCard(
              context,
              title: '🎨 Appearance',
              children: [
                _buildSettingTile(
                  context,
                  icon: Icons.dark_mode,
                  title: 'Dark Mode',
                  subtitle: isDarkMode ? 'ON' : 'OFF',
                  trailing: Switch(
                    value: isDarkMode,
                    onChanged: _toggleDarkMode,
                    activeColor: const Color(0xFF2196F3),
                  ),
                ),
              ],
            ),

            // Notifications Section
            _buildCard(
              context,
              title: '🔔 Notifications',
              children: [
                _buildSettingTile(
                  context,
                  icon: Icons.notifications,
                  title: 'Push Notifications',
                  subtitle: pushNotifications ? 'Enabled' : 'Disabled',
                  trailing: Switch(
                    value: pushNotifications,
                    onChanged: _togglePushNotifications,
                    activeColor: const Color(0xFF2196F3),
                  ),
                ),
                const SizedBox(height: 12),
                _buildSettingTile(
                  context,
                  icon: Icons.location_on,
                  title: 'Location Sharing',
                  subtitle: locationSharing ? 'ON' : 'OFF',
                  trailing: Switch(
                    value: locationSharing,
                    onChanged: (value) => setState(() => locationSharing = value),
                    activeColor: const Color(0xFF2196F3),
                  ),
                ),
                const SizedBox(height: 12),
                _buildAlertRadiusDropdown(),
              ],
            ),

            // Admin Section
            _buildCard(
              context,
              title: '👨‍💼 Admin Panel',
              children: [
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _showAdminDialog,
                    icon: const Icon(Icons.admin_panel_settings),
                    label: Text(
                      isAdminUser ? 'Admin Panel Unlocked ✓' : 'Access Admin Panel',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isAdminUser ? Colors.green : Colors.orange,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ),
                if (isAdminUser)
                  const SizedBox(height: 12),
                if (isAdminUser)
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (context) => const AdminPanelScreen()),
                        );
                      },
                      icon: const Icon(Icons.dashboard),
                      label: const Text('Go to Admin Dashboard'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2196F3),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ),
              ],
            ),

            // About Section
            _buildCard(
              context,
              title: 'ℹ️ About',
              children: [
                _buildSettingTile(
                  context,
                  icon: Icons.info,
                  title: 'App Version',
                  subtitle: 'v1.0.0',
                ),
                const SizedBox(height: 12),
                _buildSettingTile(
                  context,
                  icon: Icons.privacy_tip,
                  title: 'Privacy Policy',
                  subtitle: 'View our privacy policy',
                  trailing: Icon(showPrivacyPolicy ? Icons.expand_less : Icons.expand_more),
                  onTap: () {
                    setState(() {
                      showPrivacyPolicy = !showPrivacyPolicy;
                      showTerms = false;
                    });
                  },
                ),
                if (showPrivacyPolicy)
                  _expandedCard(context, title: 'Your Privacy Matters', content: '''
This application is designed to enhance community safety.

• We collect only essential information such as location for alerts.
• Incident reports are used to warn nearby users.
• Your personal data is never sold or shared.
• Data is securely stored using Firebase services.

By using this app, you agree to our privacy practices.
'''),
                const SizedBox(height: 12),
                _buildSettingTile(
                  context,
                  icon: Icons.description,
                  title: 'Terms & Conditions',
                  subtitle: 'Read our terms',
                  trailing: Icon(showTerms ? Icons.expand_less : Icons.expand_more),
                  onTap: () {
                    setState(() {
                      showTerms = !showTerms;
                      showPrivacyPolicy = false;
                    });
                  },
                ),
                if (showTerms)
                  _expandedCard(context, title: 'Terms & Conditions', content: '''
By using this application, you agree to the following:

• Users must provide accurate incident information.
• False reporting may result in account suspension.
• This app provides safety assistance, not guarantees.
• Admin decisions regarding reports are final.

Please use the application responsibly.
'''),
              ],
            ),

            // Logout
            Container(
              margin: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _logout,
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildCard(BuildContext context, {required String title, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _containerColor(context),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.06),
            blurRadius: 8,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: _textColor(context))),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildSettingTile(BuildContext context,
      {required IconData icon, required String title, required String subtitle, Widget? trailing, VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _containerColor(context),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.black.withOpacity(0.3)
                  : Colors.black.withOpacity(0.05),
              blurRadius: 8,
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(icon, size: 26, color: const Color(0xFF2196F3)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: _textColor(context))),
                  const SizedBox(height: 4),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _textColor(context, subtitle: true))),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      ),
    );
  }

  Widget _expandedCard(BuildContext context, {required String title, required String content}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _containerColor(context),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).brightness == Brightness.dark
                ? Colors.black.withOpacity(0.3)
                : Colors.black.withOpacity(0.06),
            blurRadius: 10,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: _textColor(context))),
          const SizedBox(height: 10),
          Text(content, style: TextStyle(fontSize: 14, height: 1.6, color: _textColor(context, subtitle: true))),
        ],
      ),
    );
  }

  Widget _buildAlertRadiusDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Icon(Icons.radar, color: const Color(0xFF2196F3), size: 24),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Alert Radius', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, color: _textColor(context))),
                const SizedBox(height: 4),
                Text(alertRadius, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: _textColor(context, subtitle: true))),
              ],
            ),
          ),
          DropdownButton<String>(
            value: alertRadius,
            items: ['500 m', '1 km', '2 km', '5 km'].map(
                  (value) => DropdownMenuItem(
                value: value,
                child: Text(value),
              ),
            ).toList(),
            onChanged: (value) async {
              if (value == null) return;

              double radiusKm = 1.0;
              if (value == '500 m') radiusKm = 0.5;
              if (value == '1 km') radiusKm = 1.0;
              if (value == '2 km') radiusKm = 2.0;
              if (value == '5 km') radiusKm = 5.0;

              setState(() {
                alertRadius = value;
                alertRadiusKm = radiusKm;
              });

              final user = FirebaseAuth.instance.currentUser;
              if (user != null) {
                await FirebaseFirestore.instance.collection('users').doc(user.uid).update({'alertRadius': radiusKm});
              }

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Alert radius set to $alertRadius')),
              );
            },
            underline: const SizedBox(),
          ),
        ],
      ),
    );
  }

  void _logout() async {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseAuth.instance.signOut();
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (route) => false,
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
