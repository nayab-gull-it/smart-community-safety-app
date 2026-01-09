import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:path_provider/path_provider.dart';

class IncidentReportScreen extends StatefulWidget {
  const IncidentReportScreen({Key? key}) : super(key: key);

  @override
  State<IncidentReportScreen> createState() => _IncidentReportScreenState();
}

class _IncidentReportScreenState extends State<IncidentReportScreen> {
  // Controllers
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final locationController = TextEditingController();
  double? latitude;
  double? longitude;

  // Loading state
  bool isLoading = false;
  bool isLoadingLocation = false;

  // Dropdowns
  String? selectedCategory;
  String? selectedSeverity;

  // Image
  File? selectedImage;
  final imagePicker = ImagePicker();

  // Options
  final List<String> categories = [
    'Crime',
    'Accident',
    'Medical Emergency',
    'Fire',
    'Flood/Natural Disaster',
    'Traffic Violation',
    'Other'
  ];
  final List<String> severityLevels = ['Low', 'Medium', 'High'];

  // Image Picker
  Future<void> _takePicture() async {
    try {
      final XFile? photo = await imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (photo != null) {
        setState(() => selectedImage = File(photo.path));
        print('✅ Photo captured: ${photo.path}'); // DEBUG

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('✅ Photo captured!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ));
        }
      }
    } catch (e) {
      print('❌ Camera error: $e'); // DEBUG
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Camera error: $e'),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  Future<void> _pickImage() async {
    try {
      final XFile? image = await imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() => selectedImage = File(image.path));
        print('✅ Image selected: ${image.path}'); // DEBUG

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('✅ Image selected!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ));
        }
      }
    } catch (e) {
      print('❌ Gallery error: $e'); // DEBUG
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Gallery error: $e'),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  // Location
  Future<void> _getLocation() async {
    try {
      setState(() => isLoadingLocation = true);

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled');
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions denied');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions permanently denied');
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      latitude = position.latitude;
      longitude = position.longitude;
      locationController.text =
      'Lat: ${latitude!.toStringAsFixed(5)}, Lng: ${longitude!.toStringAsFixed(5)}';

      print('✅ Location: $latitude, $longitude'); // DEBUG

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Location fetched!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 2),
        ));
      }
    } catch (e) {
      print('❌ Location error: $e'); // DEBUG
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Location error: $e'),
          backgroundColor: Colors.red,
        ));
      }
    } finally {
      setState(() => isLoadingLocation = false);
    }
  }

  // Submit Incident
  Future<void> _submitIncident() async {
    // Validation
    if (titleController.text.trim().isEmpty) {
      _showError('Please enter incident title');
      return;
    }

    if (selectedCategory == null) {
      _showError('Please select a category');
      return;
    }

    if (descriptionController.text.trim().isEmpty) {
      _showError('Please enter description');
      return;
    }

    if (latitude == null || longitude == null) {
      _showError('Please fetch your location');
      return;
    }

    if (selectedSeverity == null) {
      _showError('Please select severity level');
      return;
    }

    setState(() => isLoading = true);

    print('📤 Starting incident submission...'); // DEBUG

    // Upload/Save Image if exists
    String? imageUrl;
    if (selectedImage != null) {
      try {
        print('💾 Saving image locally...');

        // Local directory mein save karo
        final directory = await getApplicationDocumentsDirectory();
        final fileName = 'incident_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final savedImage = File('${directory.path}/$fileName');

        await selectedImage!.copy(savedImage.path);
        imageUrl = savedImage.path;

        print('✅ Image saved locally: $imageUrl');

      } catch (e) {
        print('❌ Image save failed: $e');
        setState(() => isLoading = false);
        _showError('Image save failed: ${e.toString()}');
        return;
      }
    }
    // Save to Firestore
    try {
      print('💾 Saving to Firestore...'); // DEBUG

      final user = FirebaseAuth.instance.currentUser;
      final incidentData = {
        'title': titleController.text.trim(),
        'description': descriptionController.text.trim(),
        'category': selectedCategory,
        'severity': selectedSeverity,
        'location_text': locationController.text,
        'latitude': latitude,
        'longitude': longitude,
        'image_url': imageUrl,
        'created_at': FieldValue.serverTimestamp(),
        'user_id': user?.uid,
        'reportedBy': user?.displayName ?? user?.email ?? 'Anonymous',
        'isVerified': false,
        'type': 'incident',
      };

      print('📦 Data to save: $incidentData'); // DEBUG

      final incidentRef = await FirebaseFirestore.instance
          .collection('incidents')
          .add(incidentData);

      print('✅ Incident saved with ID: ${incidentRef.id}'); // DEBUG

      // Optional: Create alert notification
      try {
        await FirebaseFirestore.instance.collection('alerts').add({
          'title': 'New Incident Reported',
          'subtitle': '${selectedSeverity} severity incident reported',
          'type': selectedSeverity == 'High'
              ? 'danger'
              : selectedSeverity == 'Medium'
              ? 'warning'
              : 'safe',
          'incidentId': incidentRef.id,
          'timestamp': FieldValue.serverTimestamp(),
          'latitude': latitude,
          'longitude': longitude,
          'category': selectedCategory,
        });
        print('✅ Alert created'); // DEBUG
      } catch (e) {
        print('⚠️ Alert creation failed: $e'); // DEBUG
      }

      setState(() => isLoading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('✅ Incident reported successfully!'),
          backgroundColor: Colors.green,
          duration: Duration(seconds: 3),
        ));

        // Clear form
        titleController.clear();
        descriptionController.clear();
        locationController.clear();
        setState(() {
          selectedCategory = null;
          selectedSeverity = null;
          selectedImage = null;
          latitude = null;
          longitude = null;
        });

        // Go back
        Navigator.pop(context);
      }
    } catch (e) {
      print('❌ Firestore error: $e'); // DEBUG
      setState(() => isLoading = false);
      _showError('Failed to save incident: ${e.toString()}');
    }
  }

  void _showError(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('⚠️ $message'),
        backgroundColor: Colors.orange,
        duration: const Duration(seconds: 3),
      ));
    }
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDarkMode ? Colors.grey[900] : Colors.white;

    return Scaffold(
      backgroundColor: isDarkMode ? Colors.black : const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Report Incident'),
        centerTitle: true,
        backgroundColor: const Color(0xFF2196F3),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  )
                ],
              ),
              child: Column(
                children: [
                  const Icon(Icons.report_problem, color: Colors.white, size: 48),
                  const SizedBox(height: 12),
                  Text('Report an Incident',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(color: Colors.white, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text('Help keep your community safe',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.white70)),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Title
            Text('Incident Title *',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextField(
              controller: titleController,
              enabled: !isLoading,
              maxLength: 50,
              decoration: InputDecoration(
                hintText: 'e.g., Car Accident, Theft...',
                prefixIcon: const Icon(Icons.title),
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: cardColor,
              ),
            ),

            const SizedBox(height: 20),

            // Category Dropdown
            Text('Category *',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!, width: 1.5),
              ),
              child: DropdownButton<String>(
                value: selectedCategory,
                hint: const Text('Select Category'),
                isExpanded: true,
                underline: const SizedBox(),
                items: categories
                    .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                    .toList(),
                onChanged: isLoading ? null : (value) => setState(() => selectedCategory = value),
              ),
            ),

            const SizedBox(height: 20),

            // Description
            Text('Description *',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            TextField(
              controller: descriptionController,
              enabled: !isLoading,
              maxLines: 4,
              maxLength: 500,
              decoration: InputDecoration(
                hintText: 'Describe what happened...',
                prefixIcon: const Icon(Icons.description),
                counterText: '',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                filled: true,
                fillColor: cardColor,
              ),
            ),

            const SizedBox(height: 20),

            // Location
            Text('Location *',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: locationController,
                    enabled: false,
                    decoration: InputDecoration(
                      hintText: 'Your GPS location',
                      prefixIcon: const Icon(Icons.location_on),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: cardColor,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                SizedBox(
                  height: 56,
                  child: ElevatedButton.icon(
                    onPressed: isLoading || isLoadingLocation ? null : _getLocation,
                    icon: const Icon(Icons.my_location),
                    label: isLoadingLocation
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                        : const Text('Get'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2196F3),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Severity
            Text('Severity Level *',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!, width: 1.5),
              ),
              child: DropdownButton<String>(
                value: selectedSeverity,
                hint: const Text('Select Severity'),
                isExpanded: true,
                underline: const SizedBox(),
                items: severityLevels.map((value) {
                  Color badgeColor = value == 'High'
                      ? Colors.red
                      : value == 'Medium'
                      ? Colors.orange
                      : Colors.green;
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: badgeColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(value),
                      ],
                    ),
                  );
                }).toList(),
                onChanged: isLoading
                    ? null
                    : (value) => setState(() => selectedSeverity = value),
              ),
            ),

            const SizedBox(height: 20),

            // Image Upload
            Text('Upload Image (Optional)',
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isLoading ? null : _takePicture,
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Camera'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isLoading ? null : _pickImage,
                    icon: const Icon(Icons.image),
                    label: const Text('Gallery'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green[600],
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            if (selectedImage != null) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                height: 200,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green, width: 2),
                ),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        selectedImage!,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
                    ),
                    Positioned(
                      top: 8,
                      right: 8,
                      child: GestureDetector(
                        onTap: () => setState(() => selectedImage = null),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),

            // Submit Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : _submitIncident,
                icon: isLoading
                    ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                )
                    : const Icon(Icons.send),
                label: Text(
                  isLoading ? 'Submitting...' : 'Submit Incident',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2196F3),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 5,
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Cancel Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isLoading ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
                label: const Text('Cancel'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey[400],
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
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
}