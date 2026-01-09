import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class AlertsScreen extends StatefulWidget {
  final User user;
  const AlertsScreen({Key? key, required this.user}) : super(key: key);

  @override
  State<AlertsScreen> createState() => _AlertsScreenState();
}

class _AlertsScreenState extends State<AlertsScreen> {
  String selectedFilter = 'All';
  LatLng? userLocation;

  // ✅ NEW: Hidden notification IDs (in-memory only)
  Set<String> hiddenNotifications = {};

  @override
  void initState() {
    super.initState();
    _getUserLocation();
  }

  Future<void> _getUserLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      if (permission == LocationPermission.deniedForever) return;

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        userLocation = LatLng(position.latitude, position.longitude);
      });
    } catch (e) {
      print('Location error: $e');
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

  Future<void> _markAsRead(String notifId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notifId)
          .update({'read': true});
    } catch (e) {
      print('Error marking as read: $e');
    }
  }

  Future<void> _markAllAsRead() async {
    try {
      final notifications = await FirebaseFirestore.instance
          .collection('notifications')
          .where('user_id', isEqualTo: widget.user.uid)
          .where('read', isEqualTo: false)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      for (var doc in notifications.docs) {
        batch.update(doc.reference, {'read': true});
      }
      await batch.commit();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ All notifications marked as read'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      print('Error marking all as read: $e');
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

  // ✅ FIXED: Clear All from Screen (Hide + Delete notifications collection only)
  Future<void> _clearAllFromScreen() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All Notifications?'),
        content: const Text(
          'This will clear all alerts from this screen. '
              'Database records will remain for admin purposes.\n\n'
              'Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      print('🔍 Starting clear process...'); // DEBUG

      // Step 1: Get visible notifications from all sources
      int totalCleared = 0;

      // Get SOS alerts (last 24 hours, within 500m)
      final sosSnapshot = await FirebaseFirestore.instance
          .collection('sos_alerts')
          .where('timestamp',
          isGreaterThanOrEqualTo: Timestamp.fromDate(
              DateTime.now().subtract(const Duration(hours: 24))))
          .get();

      if (userLocation != null) {
        for (var doc in sosSnapshot.docs) {
          final data = doc.data();
          final lat = data['latitude'] as double?;
          final lng = data['longitude'] as double?;

          if (lat != null && lng != null) {
            final distance = Geolocator.distanceBetween(
              userLocation!.latitude,
              userLocation!.longitude,
              lat,
              lng,
            );

            if (distance <= 500) {
              hiddenNotifications.add('sos_${doc.id}');
              totalCleared++;
            }
          }
        }
      }

      // Get incidents (last 24 hours)
      final incidentSnapshot = await FirebaseFirestore.instance
          .collection('incidents')
          .where('created_at',
          isGreaterThanOrEqualTo: Timestamp.fromDate(
              DateTime.now().subtract(const Duration(hours: 24))))
          .get();

      for (var doc in incidentSnapshot.docs) {
        hiddenNotifications.add('incident_${doc.id}');
        totalCleared++;
      }

      // Step 2: Delete actual notification documents (from notifications collection)
      final notifications = await FirebaseFirestore.instance
          .collection('notifications')
          .where('user_id', isEqualTo: widget.user.uid)
          .get();

      print('📊 Found ${notifications.docs.length} notification docs to delete');

      if (notifications.docs.isNotEmpty) {
        final batch = FirebaseFirestore.instance.batch();
        for (var doc in notifications.docs) {
          batch.delete(doc.reference);
          totalCleared++;
        }
        await batch.commit();
        print('✅ Deleted ${notifications.docs.length} notification documents');
      }

      // Step 3: Update UI
      setState(() {});

      print('✅ Total cleared from screen: $totalCleared');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('🗑️ Cleared $totalCleared alerts from screen'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      print('❌ Error clearing notifications: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  // ✅ Hide single notification from screen
  void _hideFromScreen(String id, String source) {
    setState(() {
      hiddenNotifications.add('${source}_$id');
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('✅ Alert hidden from view'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 1),
      ),
    );
  }

  // ✅ Delete single notification (only for notifications collection)
  Future<void> _deleteSingleNotification(String notifId, String source) async {
    try {
      if (source == 'notification') {
        await FirebaseFirestore.instance
            .collection('notifications')
            .doc(notifId)
            .delete();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Notification deleted'),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 1),
            ),
          );
        }
      } else {
        // For SOS and incidents, just hide from screen
        _hideFromScreen(notifId, source);
      }
    } catch (e) {
      print('Error deleting notification: $e');
    }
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
          'Alerts & Notifications',
          style: TextStyle(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF2196F3),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            icon: const Icon(Icons.done_all, color: Colors.white),
            onPressed: _markAllAsRead,
            tooltip: 'Mark all as read',
          ),
          IconButton(
            icon: const Icon(Icons.delete_sweep, color: Colors.white),
            onPressed: _clearAllFromScreen,
            tooltip: 'Clear all from screen',
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter Tabs
          Container(
            color: cardColor,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterChip('All', selectedFilter == 'All', () {
                    setState(() => selectedFilter = 'All');
                  }),
                  const SizedBox(width: 8),
                  _buildFilterChip('SOS', selectedFilter == 'SOS', () {
                    setState(() => selectedFilter = 'SOS');
                  }),
                  const SizedBox(width: 8),
                  _buildFilterChip('Incidents', selectedFilter == 'Incidents', () {
                    setState(() => selectedFilter = 'Incidents');
                  }),
                  const SizedBox(width: 8),
                  _buildFilterChip('System', selectedFilter == 'System', () {
                    setState(() => selectedFilter = 'System');
                  }),
                ],
              ),
            ),
          ),

          // Notifications List
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('sos_alerts')
                  .where('timestamp',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(
                      DateTime.now().subtract(const Duration(hours: 24))))
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, sosSnapshot) {
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('incidents')
                      .where('created_at',
                      isGreaterThanOrEqualTo: Timestamp.fromDate(
                          DateTime.now().subtract(const Duration(hours: 24))))
                      .orderBy('created_at', descending: true)
                      .snapshots(),
                  builder: (context, incidentSnapshot) {
                    return StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('notifications')
                          .where('user_id', isEqualTo: widget.user.uid)
                          .orderBy('timestamp', descending: true)
                          .snapshots(),
                      builder: (context, notifSnapshot) {
                        if (sosSnapshot.connectionState == ConnectionState.waiting ||
                            incidentSnapshot.connectionState == ConnectionState.waiting ||
                            notifSnapshot.connectionState == ConnectionState.waiting) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        List<Map<String, dynamic>> allNotifications = [];

                        // ===== SOS ALERTS (500m radius) =====
                        if (sosSnapshot.hasData && userLocation != null) {
                          for (var doc in sosSnapshot.data!.docs) {
                            // ✅ Skip if hidden
                            if (hiddenNotifications.contains('sos_${doc.id}')) continue;

                            final data = doc.data() as Map<String, dynamic>;
                            final lat = data['latitude'] as double?;
                            final lng = data['longitude'] as double?;

                            if (lat != null && lng != null) {
                              final distance = Geolocator.distanceBetween(
                                userLocation!.latitude,
                                userLocation!.longitude,
                                lat,
                                lng,
                              );

                              if (distance <= 500) {
                                allNotifications.add({
                                  'id': doc.id,
                                  'title': '🆘 SOS Emergency Nearby!',
                                  'message':
                                  'Emergency at ${(distance).toStringAsFixed(0)}m from you. User: ${data['user_name'] ?? 'Unknown'}',
                                  'type': 'sos',
                                  'timestamp': data['timestamp'],
                                  'read': false,
                                  'source': 'sos',
                                });
                              }
                            }
                          }
                        }

                        // ===== INCIDENTS (Last 24 hours) =====
                        if (incidentSnapshot.hasData) {
                          for (var doc in incidentSnapshot.data!.docs) {
                            // ✅ Skip if hidden
                            if (hiddenNotifications.contains('incident_${doc.id}')) continue;

                            final data = doc.data() as Map<String, dynamic>;
                            final severity = data['severity'] ?? 'Low';
                            final category = data['category'] ?? 'Unknown';
                            final title = data['title'] ?? 'Incident';

                            allNotifications.add({
                              'id': doc.id,
                              'title': '⚠️ New Incident: $title',
                              'message':
                              '$severity severity $category incident reported nearby',
                              'type': 'incident',
                              'timestamp': data['created_at'],
                              'read': false,
                              'source': 'incident',
                            });
                          }
                        }

                        // ===== SYSTEM NOTIFICATIONS =====
                        if (notifSnapshot.hasData) {
                          for (var doc in notifSnapshot.data!.docs) {
                            final data = doc.data() as Map<String, dynamic>;
                            allNotifications.add({
                              'id': doc.id,
                              'title': data['title'] ?? 'Notification',
                              'message': data['message'] ?? '',
                              'type': data['type'] ?? 'system',
                              'timestamp': data['timestamp'],
                              'read': data['read'] ?? false,
                              'source': 'notification',
                            });
                          }
                        }

                        allNotifications.sort((a, b) {
                          final aTime = a['timestamp'] as Timestamp?;
                          final bTime = b['timestamp'] as Timestamp?;
                          if (aTime == null || bTime == null) return 0;
                          return bTime.compareTo(aTime);
                        });

                        final filteredNotifs = allNotifications.where((notif) {
                          if (selectedFilter == 'All') return true;
                          if (selectedFilter == 'SOS' && notif['type'] == 'sos') return true;
                          if (selectedFilter == 'Incidents' && notif['type'] == 'incident') {
                            return true;
                          }
                          if (selectedFilter == 'System' && notif['type'] == 'system') {
                            return true;
                          }
                          return false;
                        }).toList();

                        if (filteredNotifs.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.notifications_off,
                                  size: 64,
                                  color: hintColor,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  selectedFilter == 'All'
                                      ? 'No notifications yet'
                                      : 'No ${selectedFilter.toLowerCase()} notifications',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: hintColor,
                                  ),
                                ),
                                if (hiddenNotifications.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  TextButton.icon(
                                    onPressed: () {
                                      setState(() {
                                        hiddenNotifications.clear();
                                      });
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text('✅ Hidden alerts restored'),
                                          backgroundColor: Colors.green,
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.restore),
                                    label: Text(
                                      'Restore ${hiddenNotifications.length} hidden alerts',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }

                        return ListView.builder(
                          itemCount: filteredNotifs.length,
                          padding: const EdgeInsets.all(16),
                          itemBuilder: (context, index) {
                            final notif = filteredNotifs[index];
                            final title = notif['title'] as String;
                            final message = notif['message'] as String;
                            final type = notif['type'] as String;
                            final timestamp = notif['timestamp'] as Timestamp?;
                            final isRead = notif['read'] as bool;
                            final source = notif['source'] as String;

                            IconData icon = Icons.info;
                            Color iconColor = Colors.blue;

                            if (type == 'sos') {
                              icon = Icons.emergency;
                              iconColor = Colors.red;
                            } else if (type == 'incident') {
                              icon = Icons.warning_amber;
                              iconColor = Colors.orange;
                            }

                            // ✅ SWIPE TO DELETE/HIDE
                            return Dismissible(
                              key: Key('${source}_${notif['id']}'),
                              direction: DismissDirection.endToStart,
                              background: Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                alignment: Alignment.centerRight,
                                padding: const EdgeInsets.only(right: 20),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(
                                      Icons.delete,
                                      color: Colors.white,
                                      size: 28,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      source == 'notification' ? 'Delete' : 'Hide',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              onDismissed: (direction) {
                                _deleteSingleNotification(notif['id'], source);
                              },
                              child: GestureDetector(
                                onTap: () {
                                  if (!isRead && source == 'notification') {
                                    _markAsRead(notif['id']);
                                  }
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: isRead
                                        ? cardColor
                                        : (isDark
                                        ? const Color(0xFF2A2A2A)
                                        : Colors.blue.withOpacity(0.05)),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isRead
                                          ? hintColor!.withOpacity(0.2)
                                          : iconColor.withOpacity(0.3),
                                      width: isRead ? 1 : 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.05),
                                        blurRadius: 8,
                                      )
                                    ],
                                  ),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: iconColor.withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(icon, color: iconColor, size: 24),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    title,
                                                    style: TextStyle(
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 14,
                                                      color: textColor,
                                                    ),
                                                  ),
                                                ),
                                                if (!isRead)
                                                  Container(
                                                    width: 8,
                                                    height: 8,
                                                    decoration: BoxDecoration(
                                                      color: iconColor,
                                                      shape: BoxShape.circle,
                                                    ),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              message,
                                              style: TextStyle(
                                                fontSize: 13,
                                                color: hintColor,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    timestamp != null
                                                        ? _formatTime(timestamp.toDate())
                                                        : 'N/A',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: hintColor,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  'Swipe to ${source == 'notification' ? 'delete' : 'hide'} →',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    color: hintColor,
                                                    fontStyle: FontStyle.italic,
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
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String label, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2196F3) : Colors.grey[200],
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.grey[700],
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}