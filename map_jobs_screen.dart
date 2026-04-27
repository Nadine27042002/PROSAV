import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

class MapJobsScreen extends StatefulWidget {
  const MapJobsScreen({super.key});

  @override
  State<MapJobsScreen> createState() => _MapJobsScreenState();
}

class _MapJobsScreenState extends State<MapJobsScreen> {
  final MapController _mapController = MapController();
  Position? _currentPosition;
  List<Map<String, dynamic>> _jobs = [];
  bool _loading = true;
  String _userType = 'prestataire';

  @override
  void initState() {
    super.initState();
    _getCurrentLocationAndJobs();
  }

  Future<void> _getCurrentLocationAndJobs() async {
    setState(() => _loading = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Activez la localisation')),
          );
        }
        setState(() => _loading = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Autorisation refusée définitivement'),
            ),
          );
        }
        setState(() => _loading = false);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );
      setState(() => _currentPosition = position);

      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        _userType = userDoc.data()?['type'] ?? 'prestataire';
      }

      List<Map<String, dynamic>> items = [];

      if (_userType == 'client') {
        // Pour un client : on affiche les techniciens (prestataires)
        final snapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('type', isEqualTo: 'prestataire')
            .get();

        for (var doc in snapshot.docs) {
          final data = doc.data();
          if (data['latitude'] != null && data['longitude'] != null) {
            double lat = data['latitude'];
            double lon = data['longitude'];
            double distance =
                Geolocator.distanceBetween(
                  position.latitude,
                  position.longitude,
                  lat,
                  lon,
                ) /
                1000;

            items.add({
              'id': doc.id,
              'title': data['name'] ?? 'Technicien',
              'category': (data['expertises'] as List?)?.first ?? 'Technicien',
              'lat': lat,
              'lon': lon,
              'distance': distance.toStringAsFixed(1),
            });
          }
        }
      } else {
        // Pour un prestataire : on affiche les demandes (jobs)
        final snapshot = await FirebaseFirestore.instance
            .collection('jobs')
            .where('status', isEqualTo: 'ouverte')
            .get();

        for (var doc in snapshot.docs) {
          final data = doc.data();
          if (data['latitude'] != null && data['longitude'] != null) {
            double lat = data['latitude'];
            double lon = data['longitude'];
            double distance =
                Geolocator.distanceBetween(
                  position.latitude,
                  position.longitude,
                  lat,
                  lon,
                ) /
                1000;

            items.add({
              'id': doc.id,
              'title': data['title'] ?? 'Demande',
              'category': data['category'] ?? 'Divers',
              'lat': lat,
              'lon': lon,
              'distance': distance.toStringAsFixed(1),
              'price': data['adminApprovedPrice'] ?? 0,
              'description': data['description'] ?? 'Aucune description',
              'photos': List<String>.from(data['photos'] ?? []),
              'clientEmail': data['clientEmail'] ?? 'Non renseigné',
              'clientId': data['clientId'],
            });
          }
        }
      }

      items.sort(
        (a, b) =>
            double.parse(a['distance']).compareTo(double.parse(b['distance'])),
      );

      setState(() {
        _jobs = items;
        _loading = false;
      });

      if (items.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _userType == 'client'
                    ? 'Aucun technicien trouvé à proximité'
                    : 'Aucune demande trouvée à proximité',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }

      _mapController.move(
        latlng.LatLng(position.latitude, position.longitude),
        12.0,
      );
    } catch (e) {
      print("Erreur map jobs: $e");
      setState(() => _loading = false);
    }
  }

  IconData _getCategoryIcon(String category) {
    if (category.contains('Électricité')) return Icons.electrical_services;
    if (category.contains('Caméra')) return Icons.videocam;
    if (category.contains('Alertes')) return Icons.notifications_active;
    if (category.contains('Incendie')) return Icons.local_fire_department;
    if (category.contains('Réseaux')) return Icons.router;
    if (category.contains('Informatique')) return Icons.computer;
    if (category.contains('Web') || category.contains('Mobile'))
      return Icons.code;
    return Icons.work;
  }

  void _onMarkerTap(Map<String, dynamic> item) {
    if (_userType == 'client') {
      _showTechnicianBrief(item);
    } else {
      _showJobDetails(item);
    }
  }

  void _showTechnicianBrief(Map<String, dynamic> tech) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 20),
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            CircleAvatar(
              radius: 30,
              backgroundColor: const Color(0xFF1976D2).withOpacity(0.1),
              child: const Icon(Icons.person, size: 30, color: Color(0xFF1976D2)),
            ),
            const SizedBox(height: 16),
            Text(
              tech['title'],
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text('Distance: ${tech['distance']} km'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.location_on, size: 16, color: Colors.grey),
                  const SizedBox(width: 4),
                  Text(
                    'À ${tech['distance']} km de vous',
                    style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1976D2),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Fermer', style: TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _acceptJob(String jobId, String clientEmail) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Mise à jour du statut de la demande
      await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
        'status': 'en_cours',
        'acceptedBy': user.uid,
        'acceptedByName': user.displayName ?? 'Technicien',
        'acceptedAt': FieldValue.serverTimestamp(),
        'technicianEmail': user.email,
      });

      if (mounted) {
        Navigator.pop(context); // Fermer le modal
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Mission acceptée ! Vous pouvez contacter le client.',
            ),
            backgroundColor: Colors.green,
          ),
        );
        _getCurrentLocationAndJobs(); // Rafraîchir la carte
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _showJobDetails(Map<String, dynamic> job) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            controller: scrollController,
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Drag Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 20),
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),

                // Header: Title & Price
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        job['title'],
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          height: 1.2,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.green.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${job['price']} DA',
                        style: const TextStyle(
                          fontSize: 18,
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Badges Row
                Wrap(
                  spacing: 12,
                  children: [
                    Chip(
                      avatar: Icon(
                        _getCategoryIcon(job['category']),
                        size: 18,
                        color: const Color(0xFF1976D2),
                      ),
                      label: Text(
                        job['category'],
                        style: const TextStyle(
                          color: Color(0xFF1976D2),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: const Color(0xFF1976D2).withOpacity(0.1),
                      side: BorderSide.none,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                    Chip(
                      avatar: const Icon(
                        Icons.location_on,
                        size: 18,
                        color: Colors.orange,
                      ),
                      label: Text(
                        '${job['distance']} km',
                        style: const TextStyle(
                          color: Colors.orange,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      backgroundColor: Colors.orange.withOpacity(0.1),
                      side: BorderSide.none,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Photos
                if ((job['photos'] as List).isNotEmpty) ...[
                  const Text(
                    'Photos',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 120,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: (job['photos'] as List).length,
                      itemBuilder: (context, index) {
                        return Container(
                          margin: const EdgeInsets.only(right: 12),
                          width: 120,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            image: DecorationImage(
                              image: NetworkImage(job['photos'][index]),
                              fit: BoxFit.cover,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // Description
                const Text(
                  'Description',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Text(
                    job['description'],
                    style: TextStyle(
                        fontSize: 15, color: Colors.grey[800], height: 1.5),
                  ),
                ),
                const SizedBox(height: 24),

                // Contact Client
                const Text(
                  'Client',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey[200]!),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.email, color: Colors.grey),
                          const SizedBox(width: 10),
                          Expanded(child: Text(job['clientEmail'])),
                        ],
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Divider(height: 1),
                      ),
                      FutureBuilder<DocumentSnapshot>(
                        future: FirebaseFirestore.instance
                            .collection('users')
                            .doc(job['clientId'])
                            .get(),
                        builder: (context, snapshot) {
                          String phone = '...';
                          if (snapshot.hasData && snapshot.data!.exists) {
                            phone = (snapshot.data!.data()
                                    as Map<String, dynamic>)['phone'] ??
                                'Non renseigné';
                          }
                          return Row(
                            children: [
                              const Icon(Icons.phone, color: Colors.grey),
                              const SizedBox(width: 10),
                              Text(phone),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),

                // Actions
                Row(
                  children: [
                    Expanded(
                      flex: 1,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'Fermer',
                          style: TextStyle(color: Colors.black87),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: () => _acceptJob(job['id'], job['clientEmail']),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF1976D2),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text(
                          'ACCEPTER',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _userType == 'client' ? 'Techniciens Proches' : 'Carte des Demandes',
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1976D2),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _getCurrentLocationAndJobs,
          ),
        ],
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF1976D2)),
            )
          : Stack(
              children: [
                FlutterMap(
                  mapController: _mapController,
                  options: MapOptions(
                    initialCenter: _currentPosition != null
                        ? latlng.LatLng(
                            _currentPosition!.latitude,
                            _currentPosition!.longitude,
                          )
                        : const latlng.LatLng(36.7525, 3.0420),
                    initialZoom: 12.0,
                  ),
                  children: [
                    TileLayer(
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'dz.techmarket.app',
                    ),
                    MarkerLayer(
                      markers: [
                        if (_currentPosition != null)
                          Marker(
                            point: latlng.LatLng(
                              _currentPosition!.latitude,
                              _currentPosition!.longitude,
                            ),
                            width: 60,
                            height: 60,
                            child: const Icon(
                              Icons.my_location,
                              color: Color(0xFF1976D2),
                              size: 40,
                            ),
                          ),
                        ..._jobs.map(
                          (job) => Marker(
                            point: latlng.LatLng(job['lat'], job['lon']),
                            width: 50,
                            height: 50,
                            child: GestureDetector(
                              onTap: () => _onMarkerTap(job),
                              child: Container(
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 4,
                                    ),
                                  ],
                                ),
                                child: Icon(
                                  _userType == 'client'
                                      ? Icons.person
                                      : _getCategoryIcon(job['category']),
                                  color: _userType == 'client'
                                      ? const Color(0xFF1976D2)
                                      : const Color.fromRGBO(255, 152, 0, 1),
                                  size: 30,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}
