import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_auth/firebase_auth.dart';

class IncidentsMapScreen extends StatefulWidget {
  const IncidentsMapScreen({Key? key}) : super(key: key);

  @override
  State<IncidentsMapScreen> createState() => _IncidentsMapScreenState();
}

class _IncidentsMapScreenState extends State<IncidentsMapScreen> {
  final MapController _mapController = MapController();
  LatLng? userLocation;
  bool locationDenied = false;
  bool mapReady = false;

  String alertRadiusText = '1 km';
  double alertRadiusKm = 1.0;

  static const LatLng defaultCenter = LatLng(31.5497, 74.3436);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _getUserLocation();
      _fetchUserAlertRadius();
    });
  }

  Future<void> _getUserLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      await Geolocator.openLocationSettings();
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      setState(() => locationDenied = true);
      return;
    }

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    setState(() {
      userLocation = LatLng(position.latitude, position.longitude);
      if (mapReady) _mapController.move(userLocation!, 15);
    });
  }

  Future<void> _fetchUserAlertRadius() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      final doc =
      await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      if (doc.exists) {
        final radius = (doc.data()?['alertRadius'] ?? 1.0).toDouble();
        setState(() {
          alertRadiusKm = radius;
          if (radius == 0.5) alertRadiusText = '500 m';
          else if (radius == 1.0) alertRadiusText = '1 km';
          else if (radius == 2.0) alertRadiusText = '2 km';
          else if (radius == 5.0) alertRadiusText = '5 km';
        });
      }
    }
  }

  String _normalizeSeverity(dynamic value) {
    final s = value.toString().toLowerCase();
    if (s.contains('high')) return 'High';
    if (s.contains('medium')) return 'Medium';
    return 'Low';
  }

  Color _severityColor(String severity) {
    switch (severity) {
      case 'High':
        return Colors.red;
      case 'Medium':
        return Colors.orange;
      default:
        return Colors.green;
    }
  }

  void _showIncidentDetails(BuildContext context, Map<String, dynamic> data) {
    final severity = _normalizeSeverity(data['severity']);
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (data['image_url'] != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  data['image_url'],
                  height: 180,
                  width: double.infinity,
                  fit: BoxFit.cover,
                ),
              ),
            const SizedBox(height: 12),
            Text(
              data['title'] ?? 'Incident',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.category,
                    size: 18, color: isDarkMode ? Colors.white70 : Colors.black54),
                const SizedBox(width: 8),
                Text(
                  data['category'] ?? 'Unknown',
                  style:
                  TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.warning,
                    size: 18, color: isDarkMode ? Colors.white70 : Colors.black54),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: _severityColor(severity).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Severity: $severity',
                    style: TextStyle(
                      color: _severityColor(severity),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              data['description'] ?? '',
              style: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black87),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // NEW: SOS Alert Details Dialog
  void _showSOSAlertDetails(BuildContext context, Map<String, dynamic> data) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.warning_amber_rounded,
                      color: Colors.red, size: 32),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '🆘 SOS EMERGENCY ALERT',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.red,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildDetailRow(
              Icons.person,
              'User',
              data['userName'] ?? 'Anonymous',
              isDarkMode,
            ),
            const SizedBox(height: 8),
            _buildDetailRow(
              Icons.access_time,
              'Time',
              _formatTimestamp(data['timestamp']),
              isDarkMode,
            ),
            const SizedBox(height: 8),
            _buildDetailRow(
              Icons.location_on,
              'Location',
              'Lat: ${data['latitude']?.toStringAsFixed(4)}, Lng: ${data['longitude']?.toStringAsFixed(4)}',
              isDarkMode,
            ),
            if (data['message'] != null && data['message'].toString().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Message:',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: isDarkMode ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                data['message'],
                style: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close Alert'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
      IconData icon, String label, String value, bool isDarkMode) {
    return Row(
      children: [
        Icon(icon, size: 18, color: isDarkMode ? Colors.white70 : Colors.black54),
        const SizedBox(width: 8),
        Text(
          '$label: ',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDarkMode ? Colors.white : Colors.black87,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54),
          ),
        ),
      ],
    );
  }

  String _formatTimestamp(dynamic timestamp) {
    if (timestamp == null) return 'Unknown';
    try {
      final dateTime = (timestamp as Timestamp).toDate();
      final now = DateTime.now();
      final difference = now.difference(dateTime);

      if (difference.inMinutes < 1) return 'Just now';
      if (difference.inMinutes < 60) return '${difference.inMinutes} min ago';
      if (difference.inHours < 24) return '${difference.inHours} hours ago';
      return '${difference.inDays} days ago';
    } catch (e) {
      return 'Unknown';
    }
  }

  void _showSafeZoneDetails(BuildContext context, Map<String, dynamic> data) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final name = data['name'] ?? 'Safe Zone';
    final radius = (data['radius_km'] ?? 0.5).toDouble();
    final description = data['description'] ?? '';

    showModalBottomSheet(
      context: context,
      backgroundColor: isDarkMode ? Colors.grey[900] : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              name,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: isDarkMode ? Colors.white : Colors.black,
              ),
            ),
            const SizedBox(height: 8),
            Text('Radius: ${radius} km',
                style:
                TextStyle(color: isDarkMode ? Colors.white70 : Colors.black54)),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(description,
                  style: TextStyle(
                      color: isDarkMode ? Colors.white70 : Colors.black54)),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  bool _isExpired(Timestamp? createdAt) {
    if (createdAt == null) return true;
    final created = createdAt.toDate();
    return DateTime.now().difference(created).inHours > 24;
  }

  Stream<QuerySnapshot> _safeZonesStream() {
    return FirebaseFirestore.instance.collection('safe_zones').snapshots();
  }

  // NEW: SOS Alerts Stream
  Stream<QuerySnapshot> _sosAlertsStream() {
    return FirebaseFirestore.instance
        .collection('sos_alerts')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Safety Map'),
        centerTitle: true,
        backgroundColor: const Color(0xFF2196F3),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: [
                const Icon(Icons.circle_notifications, color: Colors.white),
                const SizedBox(width: 12),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButton<String>(
                      value: alertRadiusText,
                      items: ['500 m', '1 km', '2 km', '5 km']
                          .map((value) => DropdownMenuItem(
                        value: value,
                        child: Text(
                          value,
                          style: TextStyle(
                            color: isDarkMode ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ))
                          .toList(),
                      onChanged: (value) async {
                        if (value == null) return;
                        setState(() {
                          alertRadiusText = value;
                          if (value == '500 m') alertRadiusKm = 0.5;
                          else if (value == '1 km') alertRadiusKm = 1.0;
                          else if (value == '2 km') alertRadiusKm = 2.0;
                          else if (value == '5 km') alertRadiusKm = 5.0;
                        });

                        final user = FirebaseAuth.instance.currentUser;
                        if (user != null) {
                          await FirebaseFirestore.instance
                              .collection('users')
                              .doc(user.uid)
                              .update({'alertRadius': alertRadiusKm});
                        }
                      },
                      underline: const SizedBox(),
                      isExpanded: true,
                      dropdownColor: isDarkMode ? Colors.grey[800] : Colors.white,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('incidents')
            .orderBy('created_at', descending: true)
            .snapshots(),
        builder: (context, incidentSnapshot) {
          if (!incidentSnapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          return StreamBuilder<QuerySnapshot>(
            stream: _safeZonesStream(),
            builder: (context, safeZoneSnapshot) {
              if (!safeZoneSnapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              // NEW: Add SOS Alerts Stream
              return StreamBuilder<QuerySnapshot>(
                stream: _sosAlertsStream(),
                builder: (context, sosSnapshot) {
                  if (!sosSnapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  // Filter incidents based on user location and radius
                  final incidentMarkers = incidentSnapshot.data!.docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    if (_isExpired(data['created_at'])) return false;

                    if (userLocation != null) {
                      final distance = Geolocator.distanceBetween(
                        userLocation!.latitude,
                        userLocation!.longitude,
                        data['latitude'],
                        data['longitude'],
                      );
                      return distance <= alertRadiusKm * 1000;
                    }
                    return true;
                  }).map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final severity = _normalizeSeverity(data['severity']);

                    return Marker(
                      width: 40,
                      height: 40,
                      point: LatLng(data['latitude'], data['longitude']),
                      child: GestureDetector(
                        onTap: () => _showIncidentDetails(context, data),
                        child: Container(
                          decoration: BoxDecoration(
                            color: _severityColor(severity),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _severityColor(severity).withOpacity(0.5),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(Icons.location_on,
                              color: Colors.white, size: 24),
                        ),
                      ),
                    );
                  }).toList();

                  // NEW: SOS Alert Markers (within 500m)
                  final sosMarkers = sosSnapshot.data!.docs.where((doc) {
                    final data = doc.data() as Map<String, dynamic>;

                    // Check if SOS is recent (within last 1 hour)
                    final timestamp = data['timestamp'] as Timestamp?;
                    if (timestamp != null) {
                      final difference = DateTime.now().difference(timestamp.toDate());
                      if (difference.inHours > 1) return false;
                    }

                    // Check if within 500m of user location
                    if (userLocation != null) {
                      final distance = Geolocator.distanceBetween(
                        userLocation!.latitude,
                        userLocation!.longitude,
                        data['latitude'],
                        data['longitude'],
                      );
                      return distance <= 500; // 500 meters
                    }
                    return false;
                  }).map((doc) {
                    final data = doc.data() as Map<String, dynamic>;

                    return Marker(
                      width: 80,
                      height: 80,
                      point: LatLng(data['latitude'], data['longitude']),
                      child: GestureDetector(
                        onTap: () => _showSOSAlertDetails(context, data),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(12),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.red.withOpacity(0.6),
                                    blurRadius: 10,
                                    spreadRadius: 3,
                                  ),
                                ],
                              ),
                              child: const Text(
                                '🆘 ALERT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: Colors.red,
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.red.withOpacity(0.5),
                                    blurRadius: 8,
                                    spreadRadius: 2,
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.warning_amber_rounded,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList();

                  // Safe Zone Markers
                  final safeZoneMarkers = safeZoneSnapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final lat = data['latitude'];
                    final lng = data['longitude'];
                    final radius = (data['radius_km'] ?? 0.5).toDouble();

                    return Marker(
                      width: radius * 20 + 60,
                      height: radius * 20 + 60,
                      point: LatLng(lat, lng),
                      child: GestureDetector(
                        onTap: () => _showSafeZoneDetails(context, data),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: double.infinity,
                              height: double.infinity,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.green.withOpacity(0.2),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.green.withOpacity(0.4),
                                    blurRadius: 12,
                                    spreadRadius: 2,
                                  ),
                                ],
                                border: Border.all(color: Colors.green, width: 2),
                              ),
                            ),
                            Text(
                              '${radius} km',
                              style: TextStyle(
                                color: isDarkMode ? Colors.white : Colors.green,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList();

                  // NEW: User Location Marker
                  final userLocationMarker = userLocation != null
                      ? Marker(
                    width: 50,
                    height: 50,
                    point: userLocation!,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.blue,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blue.withOpacity(0.5),
                            blurRadius: 10,
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.person_pin_circle,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                  )
                      : null;

                  return FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: userLocation ?? defaultCenter,
                      initialZoom: 13,
                      onMapReady: () {
                        mapReady = true;
                        if (userLocation != null) {
                          _mapController.move(userLocation!, 15);
                        }
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.example.safety_app',
                      ),
                      if (userLocation != null)
                        CircleLayer(
                          circles: [
                            CircleMarker(
                              point: userLocation!,
                              radius: alertRadiusKm * 1000,
                              useRadiusInMeter: true,
                              color: Colors.blue.withOpacity(0.15),
                              borderColor: Colors.blue,
                              borderStrokeWidth: 2,
                            ),
                          ],
                        ),
                      if (safeZoneMarkers.isNotEmpty)
                        MarkerLayer(markers: safeZoneMarkers),
                      MarkerLayer(markers: incidentMarkers),
                      // NEW: Add SOS Markers
                      if (sosMarkers.isNotEmpty)
                        MarkerLayer(markers: sosMarkers),
                      // NEW: Add User Location Marker
                      if (userLocationMarker != null)
                        MarkerLayer(markers: [userLocationMarker]),
                      const SimpleAttributionWidget(
                        source: Text('OpenStreetMap contributors'),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}
