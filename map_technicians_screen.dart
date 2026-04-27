// lib/screens/map_technicians_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

class MapTechniciansScreen extends StatefulWidget {
  const MapTechniciansScreen({super.key});

  @override
  State<MapTechniciansScreen> createState() => _MapTechniciansScreenState();
}

class _MapTechniciansScreenState extends State<MapTechniciansScreen> {
  final MapController _mapController = MapController();
  Position? _currentPosition;
  List<Map<String, dynamic>> _technicians = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _getCurrentLocationAndTechnicians();
  }

  Future<void> _getCurrentLocationAndTechnicians() async {
    setState(() => _loading = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Activez la localisation dans les paramètres'),
            ),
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

      // Récupérer UNIQUEMENT les prestataires (Sécurité & Performance)
      final snapshot = await FirebaseFirestore.instance
          .collection('users')
          .where('type', isEqualTo: 'prestataire') // Filtre serveur
          .get();

      List<Map<String, dynamic>> techs = [];

      for (var doc in snapshot.docs) {
        final data = doc.data();

        // Vérifier que latitude et longitude existent et ne sont pas null
        if (data['latitude'] == null || data['longitude'] == null) {
          continue; // Ignorer ce technicien s'il n'a pas de coordonnées
        }

        final double lat = data['latitude'];
        final double lon = data['longitude'];

        final double distance =
            Geolocator.distanceBetween(
              position.latitude,
              position.longitude,
              lat,
              lon,
            ) /
            1000;

        techs.add({
          'id': doc.id,
          'name': data['name'] ?? 'Technicien',
          'type': data['type'] ?? 'client',
          'phone': data['phone'] ?? 'Non défini',
          'email': data['email'] ?? 'Non renseigné',
          'expertises': List<String>.from(data['expertises'] ?? []),
          'photoUrl': data['photoUrl'],
          'lat': lat,
          'lon': lon,
          'distance': distance.toStringAsFixed(1),
          'disponible': data['disponible'] ?? false,
        });
      }

      techs.sort(
        (a, b) =>
            double.parse(a['distance']).compareTo(double.parse(b['distance'])),
      );

      setState(() {
        _technicians = techs;
        _loading = false;
      });

      if (techs.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Aucun technicien trouvé avec localisation'),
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
      debugPrint('Erreur map: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
      setState(() => _loading = false);
    }
  }

  String _generateChatId(String uid1, String uid2) {
    final List<String> ids = [uid1, uid2];
    ids.sort();
    return ids.join('_');
  }

  void _showTechnicianDialog(Map<String, dynamic> tech) {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    final chatId = _generateChatId(currentUser.uid, tech['id']);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 50,
              backgroundColor: tech['type'] == 'prestataire'
                  ? const Color.fromARGB(255, 236, 144, 4)
                  : Colors.orange,
              child: tech['photoUrl'] != null && tech['photoUrl'].isNotEmpty
                  ? ClipOval(
                      child: Image.network(
                        tech['photoUrl'],
                        width: 100,
                        height: 100,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) =>
                            const Icon(
                              Icons.person,
                              size: 60,
                              color: Colors.white,
                            ),
                      ),
                    )
                  : const Icon(Icons.person, size: 60, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Text(
              tech['name'],
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Chip(
              label: Text(
                tech['type'] == 'prestataire' ? 'Technicien' : 'Client',
                style: const TextStyle(color: Colors.white),
              ),
              backgroundColor: tech['type'] == 'prestataire'
                  ? const Color(0xFF1976D2)
                  : Colors.orange,
            ),
            Text(
              '${tech['distance']} km',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.email, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  tech['email'],
                  style: const TextStyle(color: Colors.black87),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (tech['expertises'].isNotEmpty)
              Wrap(
                spacing: 8,
                children: (tech['expertises'] as List)
                    .map<Widget>(
                      (e) => Chip(
                        label: Text(e.toString()),
                        backgroundColor: const Color(
                          0xFF1976D2,
                        ).withOpacity(0.1),
                      ),
                    )
                    .toList(),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(
                    context,
                    '/chat_conversation',
                    arguments: {
                      'chatId': chatId,
                      'otherName': tech['name'],
                      'otherUserId': tech['id'],
                    },
                  );
                },
                icon: const Icon(Icons.chat_bubble),
                label: const Text('Contacter ce technicien'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1976D2),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Techniciens près de moi'),
        backgroundColor: Colors.white,
        elevation: 0,
        titleTextStyle: const TextStyle(
          color: Color(0xFF1976D2),
          fontWeight: FontWeight.bold,
        ),
        iconTheme: const IconThemeData(color: Color(0xFF1976D2)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _getCurrentLocationAndTechnicians,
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
                        // CLIENT → BLEU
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
                              size: 50,
                            ),
                          ),

                        // TECHNICIENS → ICÔNE PERSONNE BLEUE TRÈS VISIBLE
                        ..._technicians.map(
                          (tech) => Marker(
                            point: latlng.LatLng(tech['lat'], tech['lon']),
                            width: 70,
                            height: 90,
                            child: GestureDetector(
                              onTap: () => _showTechnicianDialog(tech),
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: tech['disponible'] == true
                                            ? Colors.green
                                            : Colors.grey,
                                        width: 3,
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Colors.black26,
                                          blurRadius: 4,
                                          offset: Offset(0, 2),
                                        ),
                                      ],
                                    ),
                                    child: CircleAvatar(
                                      radius: 22,
                                      backgroundColor: Colors.grey[200],
                                      backgroundImage: tech['photoUrl'] != null
                                          ? NetworkImage(tech['photoUrl'])
                                          : null,
                                      child: tech['photoUrl'] == null
                                          ? Icon(
                                              Icons.person,
                                              color: tech['disponible'] == true
                                                  ? Colors.green
                                                  : Colors.grey,
                                              size: 24,
                                            )
                                          : null,
                                    ),
                                  ),
                                  Container(
                                    margin: const EdgeInsets.only(top: 4),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black87,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '${tech['distance']} km',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 9,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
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
