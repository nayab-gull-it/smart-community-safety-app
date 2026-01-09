import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';

class EmergencyContactsScreen extends StatefulWidget {
  const EmergencyContactsScreen({Key? key}) : super(key: key);

  @override
  State<EmergencyContactsScreen> createState() => _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState extends State<EmergencyContactsScreen> {
  // Emergency contacts list
  final List<Map<String, dynamic>> emergencyContacts = const [
    {
      'name': 'Police (Emergency)',
      'number': '15',
      'icon': Icons.local_police,
      'color': Color(0xFF1976D2),
      'description': '24/7 Emergency Police Helpline',
    },
    {
      'name': 'Rescue 1122',
      'number': '1122',
      'icon': Icons.emergency,
      'color': Color(0xFFD32F2F),
      'description': 'Emergency Rescue Service',
    },
    {
      'name': 'Ambulance',
      'number': '115',
      'icon': Icons.local_hospital,
      'color': Color(0xFFC62828),
      'description': 'Medical Emergency Ambulance',
    },
    {
      'name': 'Fire Brigade',
      'number': '16',
      'icon': Icons.fire_truck,
      'color': Color(0xFFE65100),
      'description': 'Fire Emergency Service',
    },
    {
      'name': 'Traffic Police',
      'number': '1915',
      'icon': Icons.traffic,
      'color': Color(0xFF0288D1),
      'description': 'Traffic Accidents & Violations',
    },
    {
      'name': 'Women Helpline',
      'number': '1043',
      'icon': Icons.woman,
      'color': Color(0xFF7B1FA2),
      'description': 'Women in Distress Helpline',
    },
    {
      'name': 'Child Protection',
      'number': '1121',
      'icon': Icons.child_care,
      'color': Color(0xFF388E3C),
      'description': 'Child Abuse & Protection',
    },
    {
      'name': 'Helpline (Edhi)',
      'number': '115',
      'icon': Icons.volunteer_activism,
      'color': Color(0xFF00897B),
      'description': 'Edhi Foundation Ambulance',
    },
  ];

  // ✅ FIXED: Make phone call with proper error handling
  Future<void> _makePhoneCall(String phoneNumber) async {
    try {
      print('📞 Attempting to call: $phoneNumber'); // DEBUG

      // Clean the number (remove spaces, dashes, etc.)
      final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
      print('📞 Clean number: $cleanNumber'); // DEBUG

      // Create URI
      final Uri launchUri = Uri(
        scheme: 'tel',
        path: cleanNumber,
      );

      print('📞 Launch URI: $launchUri'); // DEBUG

      // Check if can launch
      final canLaunch = await canLaunchUrl(launchUri);
      print('📞 Can launch: $canLaunch'); // DEBUG

      if (canLaunch) {
        final launched = await launchUrl(
          launchUri,
          mode: LaunchMode.externalApplication, // ✅ IMPORTANT: Force external app
        );
        print('📞 Launched: $launched'); // DEBUG

        if (!launched) {
          throw Exception('Failed to launch dialer');
        }
      } else {
        throw Exception('Cannot launch phone dialer');
      }
    } catch (e) {
      print('❌ Call error: $e'); // DEBUG
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('❌ Could not launch dialer: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // ✅ Request phone permission (optional, for better UX)
  Future<bool> _requestPhonePermission() async {
    try {
      final status = await Permission.phone.request();
      return status.isGranted;
    } catch (e) {
      print('Permission error: $e');
      return true; // Continue anyway, dialer doesn't always need permission
    }
  }

  // Show confirmation dialog
  Future<void> _showCallConfirmation(String name, String number) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.phone, color: Colors.green),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Call $name?',
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('You are about to call:'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.phone, color: Colors.green),
                  const SizedBox(width: 8),
                  Text(
                    number,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.orange, size: 18),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This will open your phone dialer',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.phone),
            label: const Text('Call Now'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
            ),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await _makePhoneCall(number);
    }
  }

  // ✅ Quick call without confirmation (for extreme emergencies)
  Future<void> _quickCall(String number) async {
    await _makePhoneCall(number);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          '🚨 Emergency Contacts',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFFD32F2F),
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Column(
        children: [
          // Warning Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.red.shade700,
                  Colors.red.shade500,
                ],
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, color: Colors.white, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'For life-threatening emergencies, call immediately!',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Quick Access (Police & Rescue 1122)
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFD32F2F), Color(0xFFC62828)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.red.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                const Text(
                  '⚡ QUICK ACCESS',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _quickCall('15'),
                        icon: const Icon(Icons.local_police),
                        label: const Text(
                          'Police\n15',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFD32F2F),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _quickCall('1122'),
                        icon: const Icon(Icons.emergency),
                        label: const Text(
                          'Rescue\n1122',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFFD32F2F),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  'All Emergency Services',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Contacts List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: emergencyContacts.length,
              itemBuilder: (context, index) {
                final contact = emergencyContacts[index];
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border(
                      left: BorderSide(
                        color: contact['color'] as Color,
                        width: 5,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => _showCallConfirmation(
                        contact['name'],
                        contact['number'],
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            // Icon
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: (contact['color'] as Color)
                                    .withOpacity(0.15),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                contact['icon'] as IconData,
                                color: contact['color'] as Color,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 16),

                            // Details
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    contact['name'],
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: isDark
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    contact['description'],
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark
                                          ? Colors.grey[400]
                                          : Colors.grey[600],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.phone,
                                        size: 14,
                                        color: contact['color'] as Color,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        contact['number'],
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: contact['color'] as Color,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // Call Button
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.green.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.phone,
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}