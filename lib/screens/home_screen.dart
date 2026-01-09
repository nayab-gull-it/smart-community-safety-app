import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'userprofile_screen.dart';
import 'incident_report_screen.dart';
import 'incidents_map_screen.dart';
import 'setting_screen.dart';
import 'alerts_screen.dart';
import 'analytics_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'emergency_contacts_screen.dart';

class HomeScreen extends StatefulWidget {
  final User user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  int reportsCount = 0;
  int alertsCount = 0;
  int safeZonesCount = 0;
  LatLng? userLocation;
  String selectedCategory = 'All';
  late AnimationController _sosAnimationController;
  late Animation<double> _sosAnimation;
  Timer? _alarmTimer;
  bool _isAlarmPlaying = false;
  final AudioPlayer _audioPlayer = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _fetchUserLocation();
    _fetchStats();

    _sosAnimationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    )..repeat(reverse: true);

    _sosAnimation = Tween<double>(begin: 1.0, end: 0.6).animate(
      CurvedAnimation(parent: _sosAnimationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _sosAnimationController.dispose();
    _alarmTimer?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Future<void> _fetchUserLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) return;
    }

    final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);

    setState(() {
      userLocation = LatLng(position.latitude, position.longitude);
    });

    // Save location to Firebase
    await FirebaseFirestore.instance
        .collection('users')
        .doc(widget.user.uid)
        .set({
      'last_latitude': position.latitude,
      'last_longitude': position.longitude,
      'last_updated': Timestamp.now(),
    }, SetOptions(merge: true));
  }

  Future<void> _fetchStats() async {
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);

    final reportsSnapshot = await FirebaseFirestore.instance
        .collection('incidents')
        .where('created_at',
        isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
        .get();

    final safeZonesSnapshot =
    await FirebaseFirestore.instance.collection('safe_zones').get();

    setState(() {
      reportsCount = reportsSnapshot.docs.length;
      safeZonesCount = safeZonesSnapshot.docs.length;
    });

    _updateNearbyAlertsCount();
  }

  Future<void> _handleSosButtonPress() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();

        final isVerified = userDoc.data()?['isVerified'] ?? false;

        if (!isVerified) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('⚠️ Only verified users can send SOS alerts'),
                backgroundColor: Colors.orange,
                duration: Duration(seconds: 3),
              ),
            );
          }
          return;
        }

        _showSosDialog();

      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _updateNearbyAlertsCount() async {
    if (userLocation == null) return;

    final snapshot = await FirebaseFirestore.instance
        .collection('incidents')
        .where('created_at',
        isGreaterThanOrEqualTo: Timestamp.fromDate(
            DateTime.now().subtract(const Duration(hours: 24))))
        .get();

    int nearbyCount = 0;
    for (var doc in snapshot.docs) {
      final data = doc.data();
      final lat = data['latitude'] as double?;
      final lon = data['longitude'] as double?;

      if (lat != null && lon != null) {
        final distance = Geolocator.distanceBetween(
          userLocation!.latitude,
          userLocation!.longitude,
          lat,
          lon,
        );
        if (distance <= 1000) nearbyCount++;
      }
    }

    setState(() => alertsCount = nearbyCount);
  }

  Future<void> _playAlarm() async {
    setState(() => _isAlarmPlaying = true);
    HapticFeedback.heavyImpact();

    try {
      await _audioPlayer.setReleaseMode(ReleaseMode.loop);
      await _audioPlayer.setVolume(1.0);
      await _audioPlayer.play(UrlSource(
          'https://actions.google.com/sounds/v1/alarms/alarm_clock.ogg'
      ));
    } catch (e) {
      print('❌ Audio error: $e');
    }

    _alarmTimer = Timer.periodic(const Duration(milliseconds: 300), (timer) {
      HapticFeedback.heavyImpact();
      if (!_isAlarmPlaying) {
        timer.cancel();
      }
    });
  }

  Future<void> _stopAlarm() async {
    setState(() => _isAlarmPlaying = false);
    _alarmTimer?.cancel();
    await _audioPlayer.stop();
  }

  void _showSosDialog() {
    int countdown = 10;
    _playAlarm();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          if (countdown == 10) {
            Timer.periodic(const Duration(seconds: 1), (timer) {
              if (countdown > 0) {
                setDialogState(() => countdown--);
              } else {
                timer.cancel();
                _stopAlarm();
                _sendSosAlert();
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('🚨 SOS Alert Sent! Emergency Services Notified'),
                    backgroundColor: Colors.red,
                    duration: Duration(seconds: 3),
                  ),
                );
              }
            });
          }

          return AlertDialog(
            backgroundColor: _isAlarmPlaying && countdown % 2 == 0
                ? Colors.red.withOpacity(0.9)
                : Colors.white,
            contentPadding: const EdgeInsets.all(20),
            title: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.emergency, color: Colors.red, size: 24),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '🆘 SOS EMERGENCY',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                      fontSize: 16,
                    ),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 8),
                  Container(
                    width: 100,
                    height: 100,
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.2),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.red, width: 4),
                    ),
                    child: Center(
                      child: Text(
                        '$countdown',
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '⚠️ Emergency alert will be sent',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.red.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Column(
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.location_on, size: 14, color: Colors.red),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Sending GPS coordinates',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.people, size: 14, color: Colors.red),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Notifying nearby users',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 6),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.admin_panel_settings, size: 14, color: Colors.red),
                            SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Alerting admin panel',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  _stopAlarm();
                  Navigator.pop(context);
                },
                style: TextButton.styleFrom(foregroundColor: Colors.blue),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _sendSosAlert() async {
    try {
      final sosDoc = await FirebaseFirestore.instance.collection('sos_alerts').add({
        'user_id': widget.user.uid,
        'user_name': widget.user.displayName ?? 'Unknown',
        'user_email': widget.user.email,
        'latitude': userLocation?.latitude ?? 0.0,
        'longitude': userLocation?.longitude ?? 0.0,
        'timestamp': Timestamp.now(),
        'status': 'active',
        'severity': 'High',
        'category': 'Emergency',
        'title': '🆘 SOS Emergency Alert',
        'description': 'Emergency assistance needed immediately!',
      });

      await FirebaseFirestore.instance.collection('incidents').add({
        'user_id': widget.user.uid,
        'reportedBy': widget.user.displayName ?? 'Unknown',
        'latitude': userLocation?.latitude ?? 0.0,
        'longitude': userLocation?.longitude ?? 0.0,
        'timestamp': Timestamp.now(),
        'created_at': Timestamp.now(),
        'severity': 'High',
        'category': 'SOS Emergency',
        'title': '🆘 SOS Alert',
        'description': 'Emergency assistance needed at this location!',
        'isVerified': true,
        'type': 'sos',
      });

      if (userLocation != null) {
        await _notifyNearbyUsers(sosDoc.id);
      }

      _fetchStats();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error sending SOS: $e')),
        );
      }
    }
  }

  Future<void> _notifyNearbyUsers(String sosId) async {
    try {
      final usersSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .get();

      for (var userDoc in usersSnapshot.docs) {
        final userData = userDoc.data();
        final userLat = userData['last_latitude'] as double?;
        final userLon = userData['last_longitude'] as double?;

        if (userLat != null && userLon != null && userLocation != null) {
          final distance = Geolocator.distanceBetween(
            userLocation!.latitude,
            userLocation!.longitude,
            userLat,
            userLon,
          );

          if (distance <= 500 && userDoc.id != widget.user.uid) {
            await FirebaseFirestore.instance
                .collection('notifications')
                .add({
              'user_id': userDoc.id,
              'title': '🚨 SOS Alert Nearby!',
              'message': 'Emergency at ${(distance / 1000).toStringAsFixed(2)}km from you',
              'type': 'sos',
              'sos_id': sosId,
              'timestamp': Timestamp.now(),
              'read': false,
              'latitude': userLocation!.latitude,
              'longitude': userLocation!.longitude,
            });
          }
        }
      }
    } catch (e) {
      print('Error notifying nearby users: $e');
    }
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);

    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Widget _buildStatCard(
      IconData icon,
      String value,
      String label,
      Color color,
      bool isDark,
      ) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
            )
          ],
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF1A1A1A),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F7FA);
    final cardColor = isDark ? const Color(0xFF1E1E1E) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A1A1A);
    final hintColor = isDark ? Colors.grey[400] : Colors.grey[600];

    return Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: const Text(
            'Community Safety',
            style: TextStyle(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF2196F3),
          elevation: 0,
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            Stack(
              children: [
                IconButton(
                  icon: const Icon(Icons.notifications_none, color: Colors.white),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => AlertsScreen(user: widget.user)),
                    );
                  },
                ),
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('notifications')
                      .where('user_id', isEqualTo: widget.user.uid)
                      .where('read', isEqualTo: false)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const SizedBox();
                    }
                    return Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        constraints: const BoxConstraints(
                          minWidth: 18,
                          minHeight: 18,
                        ),
                        child: Center(
                          child: Text(
                            '${snapshot.data!.docs.length}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.settings, color: Colors.white),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.person_outline, color: Colors.white),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
            ),
          ],
        ),
        body: SingleChildScrollView(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
          // SOS BUTTON
          Padding(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ScaleTransition(
              scale: _sosAnimation,
              child: GestureDetector(
                onTap: _handleSosButtonPress,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.red.withOpacity(0.6),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: const Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.emergency, color: Colors.white, size: 48),
                      SizedBox(height: 4),
                      Text(
                        'SOS',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // STATS
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              _buildStatCard(Icons.report, reportsCount.toString(), 'Reports Today', Colors.blue, isDark),
              const SizedBox(width: 12),
              _buildStatCard(Icons.notifications, alertsCount.toString(), 'Near You', Colors.orange, isDark),
              const SizedBox(width: 12),
              _buildStatCard(Icons.location_on, safeZonesCount.toString(), 'Safe Zones', Colors.green, isDark),
            ],
          ),
        ),
        const SizedBox(height: 24),

                // ===== QUICK ACTIONS =====
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      // First Row - Report & Map
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const IncidentReportScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.add_location),
                              label: const Text('Report'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF2196F3),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const IncidentsMapScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.map),
                              label: const Text('Map'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 12),

                      // Second Row - Stats & Emergency
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const AnalyticsScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.analytics),
                              label: const Text('Stats'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.purple,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const EmergencyContactsScreen(),
                                  ),
                                );
                              },
                              icon: const Icon(Icons.phone_in_talk),
                              label: const Text('Emergency'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.red,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 14),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
        const SizedBox(height: 28),

        // ALERTS HEADER
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Text(
                'Nearby Alerts',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: textColor,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: hintColor!.withOpacity(0.3)),
                ),
                child: DropdownButton<String>(
                  value: selectedCategory,
                  underline: const SizedBox(),
                  dropdownColor: cardColor,
                  style: TextStyle(color: textColor),
                  items: <String>['All', 'High', 'Medium', 'Low']
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => selectedCategory = val);
                    }
                  },
                ),
              )
            ],
          ),
        ),
        const SizedBox(height: 12),

        // INCIDENTS LIST WITH IMAGES
        StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('incidents')
                .orderBy('created_at', descending: true)
                .limit(20)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.check_circle, size: 48, color: Colors.green.withOpacity(0.5)),
                        const SizedBox(height: 12),
                        Text('No recent incidents', style: TextStyle(fontSize: 16, color: hintColor)),
                      ],
                    ),
                  ),
                );
              }

              final filteredDocs = snapshot.data!.docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final severity = data['severity'] ?? 'Low';
                if (selectedCategory != 'All' && selectedCategory != severity) {
                  return false;
                }
                return true;
              }).toList();

              if (filteredDocs.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Center(
                    child: Text('No alerts in this category', style: TextStyle(color: hintColor)),
                  ),
                );
              }

              return Column(
                  children: filteredDocs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final title = data['title'] ?? 'Unknown';
                    final description = data['description'] ?? '';
                    final severity = data['severity'] ?? 'Low';
                    final category = data['category'] ?? 'Other';
                    final timestamp = data['created_at'] as Timestamp?;
                    final imageUrl = data['image_url'] as String?;

                    Color severityColor = Colors.green;
                    IconData severityIcon = Icons.check_circle;
                    if (severity == 'High') {
                      severityColor = Colors.red;
                      severityIcon = Icons.warning_amber;
                    } else if (severity == 'Medium') {
                      severityColor = Colors.orange;
                      severityIcon = Icons.error_outline;
                    }

                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(12),
                        border: Border(left: BorderSide(color: severityColor, width: 5)),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 8,
                          )
                        ],
                      ),
                      child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                      // SEVERITY ICON
                      Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: severityColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(severityIcon, color: severityColor, size: 24),
                    ),
                    const SizedBox(width: 12),

                    // TEXT CONTENT
                    Expanded(
                    child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    Text(
                    title,
                    style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: textColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(category, style: TextStyle(fontSize: 12, color: hintColor)),
                    if (description.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                    description,
                    style: TextStyle(
                    fontSize: 11,
                    color: hintColor,
                    fontStyle: FontStyle.italic,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                    timestamp != null ? _formatTime(timestamp.toDate()) : 'N/A',
                    style: TextStyle(fontSize: 11, color: hintColor),
                    ),
                    ],
                    ),
                    ),

                    // IMAGE THUMBNAIL
                    if (imageUrl != null && imageUrl.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    GestureDetector(
                    onTap: () {
                    // Show full image
                    showDialog(
                    context: context,
                    builder: (context) => Dialog(
                    backgroundColor: Colors.transparent,
                    child: Stack(
                    children: [
                    Center(
                    child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                    File(imageUrl),
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, trace) {
                    return Container(
                    padding: const EdgeInsets.all(20),
                    color: Colors.black87,
                    child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                    Icon(Icons.error_outline, color: Colors.red, size: 48),
                      SizedBox(height: 8),
                      Text('Failed to load image', style: TextStyle(color: Colors.white)),
                    ],
                    ),
                    );
                    },
                    ),
                    ),
                    ),
                      Positioned(
                        top: 10,
                        right: 10,
                        child: GestureDetector(
                          onTap: () => Navigator.pop(context),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 24),
                          ),
                        ),
                      ),
                    ],
                    ),
                    ),
                    );
                    },
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Image.file(
                            File(imageUrl),
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, trace) {
                              return const Icon(Icons.broken_image, color: Colors.grey, size: 30);
                            },
                          ),
                        ),
                      ),
                    ),
                    ],
                          ],
                      ),
                    );
                  }).toList(),
              );
            },
        ),
                const SizedBox(height: 30),
              ],
          ),
        ),
    );
  }
}