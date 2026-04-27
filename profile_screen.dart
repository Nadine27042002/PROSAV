import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final User? user = FirebaseAuth.instance.currentUser;

  // Design System Moderne
  final Color primaryColor = const Color(0xFF1976D2);
  final Color backgroundColor = const Color(0xFFF8FAFC);
  final Color surfaceColor = Colors.white;
  final Color textColor = const Color(0xFF1E293B);
  final Color textLightColor = const Color(0xFF64748B);

  String name = 'Chargement...';
  String email = '';
  String phone = '';
  String city = '';
  String type = 'client';
  String address = '';
  bool available = true;
  Timestamp? locationUpdatedAt;
  String? photoUrl;

  // Listes pour technicien
  List<String> expertises = [];
  List<String> additionalPhotos = [];

  double averageRating = 0.0;
  int reviewCount = 0;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUpdatingLocation = false;

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _cityController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();

      if (doc.exists) {
        final data = doc.data()!;
        if (mounted) {
          setState(() {
            name = data['name'] ?? 'Utilisateur';
            email = data['email'] ?? user!.email ?? 'Non renseigné';
            phone = data['phone'] ?? 'Non renseigné';
            city = data['city'] ?? 'Non renseignée';
            type = data['type'] ?? 'client';
            address = data['address'] ?? '';
            locationUpdatedAt = data['locationUpdatedAt'];
            photoUrl = data['photoUrl'];
            available = data['available'] ?? true;

            // Chargement listes technicien
            expertises = List<String>.from(data['expertises'] ?? []);
            // Fusionner les photos d'inscription (workPhotos) et les photos ajoutées (additionalPhotos)
            final workPhotosList = List<String>.from(data['workPhotos'] ?? []);
            final addedPhotosList = List<String>.from(
              data['additionalPhotos'] ?? [],
            );
            additionalPhotos = {...workPhotosList, ...addedPhotosList}.toList();

            averageRating = (data['averageRating'] ?? 0.0).toDouble();
            reviewCount = data['reviewCount'] ?? 0;

            _nameController.text = name;
            _phoneController.text = phone;
            _cityController.text = city;

            _isLoading = false;
          });
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    } catch (e) {
      debugPrint('Erreur chargement profil : $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- GESTION PHOTO PROFIL ---
  Future<void> _pickAndUploadProfilePhoto() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 70,
      );
      if (image == null) return;

      setState(() => _isSaving = true);

      // Méthode simple : Base64 (Pour Firebase Storage, voir _uploadAdditionalPhoto)
      final bytes = await File(image.path).readAsBytes();
      final String base64Image = base64Encode(bytes);

      // Optionnel : Upload vers Firebase Storage serait mieux ici pour la performance
      // Mais on garde la logique existante si vous utilisez Base64 pour le profil

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({
            'photoUrl': base64Image,
            'updatedAt': FieldValue.serverTimestamp(),
          });

      setState(() {
        photoUrl = base64Image;
        _isSaving = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Photo de profil mise à jour !')),
        );
      }
    } catch (e) {
      debugPrint('Erreur upload : $e');
      setState(() => _isSaving = false);
    }
  }

  // --- GESTION GALERIE TRAVAUX (Technicien) ---
  Future<void> _uploadAdditionalPhoto() async {
    if (additionalPhotos.length >= 5) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Vous avez atteint la limite de 5 photos."),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 80,
      );
      if (image == null) return;

      setState(() => _isSaving = true);

      // Conversion en Base64 (Méthode simple sans Storage)
      final bytes = await File(image.path).readAsBytes();

      // Vérification de la taille (Firestore limite à 1Mo par document)
      if (bytes.length > 800 * 1024) {
        // Limite à 800 Ko pour être sûr
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "⚠️ Cette photo est trop lourde. Veuillez choisir une photo plus légère ou réduire sa résolution.",
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      final String base64Image = base64Encode(bytes);

      // Mise à jour Firestore (ajout au tableau)
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({
            'additionalPhotos': FieldValue.arrayUnion([base64Image]),
          });

      setState(() {
        additionalPhotos.add(base64Image);
        _isSaving = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "❌ Impossible d'ajouter la photo. Vérifiez votre connexion internet.",
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteAdditionalPhoto(String url) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({
            'additionalPhotos': FieldValue.arrayRemove([url]),
            'workPhotos': FieldValue.arrayRemove([
              url,
            ]), // Suppression compatible avec les photos d'inscription
          });
      setState(() {
        additionalPhotos.remove(url);
      });
    } catch (e) {
      debugPrint("Erreur suppression: $e");
    }
  }

  // --- GESTION LOCALISATION ---
  Future<void> _updateLocation() async {
    setState(() => _isUpdatingLocation = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted)
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('Activez le GPS')));
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      String addressStr =
          "Lat: ${position.latitude}, Lng: ${position.longitude}";
      try {
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );
        if (placemarks.isNotEmpty) {
          final p = placemarks[0];
          addressStr = "${p.street ?? ''}, ${p.locality ?? ''}";
        }
      } catch (_) {}

      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({
            'latitude': position.latitude,
            'longitude': position.longitude,
            'address': addressStr,
            'locationUpdatedAt': FieldValue.serverTimestamp(),
          });

      setState(() {
        address = addressStr;
        locationUpdatedAt = Timestamp.now();
      });

      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Localisation mise à jour !'),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
    } finally {
      if (mounted) setState(() => _isUpdatingLocation = false);
    }
  }

  // --- GESTION DISPONIBILITÉ ---
  Future<void> _toggleAvailability(bool value) async {
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .update({'available': value});
      setState(() => available = value);
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Erreur de mise à jour")));
    }
  }

  // --- UI HELPERS ---
  void _showEditDialog(String title, String field, String currentValue) {
    final controller = TextEditingController(text: currentValue);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Modifier $title'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: title,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (controller.text.trim().isNotEmpty) {
                await FirebaseFirestore.instance
                    .collection('users')
                    .doc(user!.uid)
                    .update({field: controller.text.trim()});
                setState(() {
                  if (field == 'name') name = controller.text.trim();
                  if (field == 'phone') phone = controller.text.trim();
                  if (field == 'city') city = controller.text.trim();
                });
                if (mounted) Navigator.pop(context);
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Widget _buildRatingStars(double rating) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        if (index < rating.floor()) {
          return const Icon(Icons.star, color: Colors.amber, size: 16);
        } else if (index < rating && rating % 1 != 0) {
          return const Icon(Icons.star_half, color: Colors.amber, size: 16);
        } else {
          return const Icon(Icons.star_border, color: Colors.amber, size: 16);
        }
      }),
    );
  }

  // --- SECTION AVIS CLIENTS (La partie demandée) ---
  Widget _buildReviewsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Avis des clients ($reviewCount)",
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1976D2),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Text(
                      averageRating.toStringAsFixed(1),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFFE65100),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.star, size: 16, color: Colors.amber),
                  ],
                ),
              ),
            ],
          ),
        ),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('reviews')
              .where('technicianId', isEqualTo: user!.uid)
              .orderBy('createdAt', descending: true)
              .limit(10) // Limiter pour la performance
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint("❌ Erreur Firestore Avis: ${snapshot.error}");
              return Container(
                padding: const EdgeInsets.all(10),
                color: Colors.red.withOpacity(0.1),
                child: Text(
                  "Index Firestore manquant pour 'reviews'. Consultez la console de débogage pour le lien de création.",
                  style: TextStyle(color: Colors.red[900], fontSize: 12),
                ),
              );
            }

            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return Container(
                padding: const EdgeInsets.all(20),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  "Aucun avis pour le moment.",
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey),
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: snapshot.data!.docs.length,
              separatorBuilder: (context, index) => const Divider(),
              itemBuilder: (context, index) {
                final review = snapshot.data!.docs[index].data() as Map<String, dynamic>;
                final String clientId = review['clientId'] ?? '';
                
                return FutureBuilder<DocumentSnapshot>(
                  future: FirebaseFirestore.instance.collection('users').doc(clientId).get(),
                  builder: (context, userSnapshot) {
                    // Fallback sur les données enregistrées dans l'avis si le chargement échoue
                    String clientName = review['clientName'] ?? "Utilisateur";
                    String? clientPhoto = review['clientPhotoUrl'];

                    // Si le document client est trouvé, on utilise le nom REEL actuel
                    if (userSnapshot.hasData && userSnapshot.data!.exists) {
                      final userData = userSnapshot.data!.data() as Map<String, dynamic>;
                      final String realName = userData['name'] ?? '';
                      if (realName.isNotEmpty) {
                        clientName = realName;
                      }
                      // On prend aussi la photo de profil la plus récente
                      if (userData['photoUrl'] != null) {
                        clientPhoto = userData['photoUrl'];
                      }
                    }

                    final double rating = (review['rating'] as num).toDouble();

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: primaryColor.withOpacity(0.1),
                        backgroundImage:
                            clientPhoto != null && clientPhoto.isNotEmpty
                            ? (clientPhoto.startsWith('http')
                                  ? NetworkImage(clientPhoto)
                                  : MemoryImage(
                                          base64Decode(
                                            clientPhoto.contains(',')
                                                ? clientPhoto.split(',').last
                                                : clientPhoto,
                                          ),
                                        )
                                        as ImageProvider)
                            : null,
                        child: clientPhoto == null || clientPhoto.isEmpty
                            ? Text(
                                clientName.isNotEmpty
                                    ? clientName[0].toUpperCase()
                                    : "U",
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                      title: Row(
                        children: [
                          Expanded(
                            child: Text(
                              clientName,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                          _buildRatingStars(rating),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          if (review['comment'] != null &&
                              review['comment'].toString().isNotEmpty)
                            Text(
                              review['comment'],
                              style: TextStyle(color: textColor.withOpacity(0.8)),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            review['createdAt'] != null
                                ? "${(review['createdAt'] as Timestamp).toDate().day}/${(review['createdAt'] as Timestamp).toDate().month}/${(review['createdAt'] as Timestamp).toDate().year}"
                                : "",
                            style: TextStyle(fontSize: 10, color: Colors.grey[500]),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  // --- BUILD METHOD ---
  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: backgroundColor,
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final bool isTechnician = type == 'prestataire';

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: const Text(
          'Mon Profil',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        backgroundColor: surfaceColor,
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          children: [
            // 1. HEADER (Photo + Nom)
            Center(
              child: Column(
                children: [
                  Stack(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: primaryColor, width: 2),
                        ),
                        child: CircleAvatar(
                          radius: 50,
                          backgroundColor: Colors.grey[200],
                          backgroundImage:
                              photoUrl != null && photoUrl!.isNotEmpty
                              ? (photoUrl!.startsWith('http')
                                    ? NetworkImage(photoUrl!)
                                    : MemoryImage(base64Decode(photoUrl!))
                                          as ImageProvider)
                              : null,
                          child: photoUrl == null || photoUrl!.isEmpty
                              ? Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                  style: const TextStyle(
                                    fontSize: 30,
                                    fontWeight: FontWeight.bold,
                                  ),
                                )
                              : null,
                        ),
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: InkWell(
                          onTap: _pickAndUploadProfilePhoto,
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                            ),
                            child: const Icon(
                              Icons.camera_alt,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(email, style: const TextStyle(color: Colors.grey)),
                  if (isTechnician)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Chip(
                        label: Text(available ? "Disponible" : "Indisponible"),
                        backgroundColor: available
                            ? Colors.green[100]
                            : Colors.red[100],
                        labelStyle: TextStyle(
                          color: available
                              ? Colors.green[800]
                              : Colors.red[800],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // 2. SWITCH DISPONIBILITÉ (Technicien uniquement)
            if (isTechnician)
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: SwitchListTile(
                  title: const Text("Disponible pour des missions"),
                  subtitle: const Text("Recevoir de nouvelles demandes"),
                  value: available,
                  activeColor: primaryColor,
                  onChanged: _toggleAvailability,
                  secondary: Icon(
                    Icons.work_history,
                    color: available ? primaryColor : Colors.grey,
                  ),
                ),
              ),

            if (isTechnician) const SizedBox(height: 16),

            // 3. INFO PERSONNELLES
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Informations",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 10),
            _buildInfoCard(
              "Nom complet",
              name,
              Icons.person,
              () => _showEditDialog('Nom', 'name', name),
            ),
            _buildInfoCard(
              "Téléphone",
              phone,
              Icons.phone,
              () => _showEditDialog('Téléphone', 'phone', phone),
            ),
            _buildInfoCard(
              "Ville",
              city,
              Icons.location_city,
              () => _showEditDialog('Ville', 'city', city),
            ),

            const SizedBox(height: 24),

            // 4. SECTION TECHNICIEN (Services, Localisation, Galerie)
            if (isTechnician) ...[
              // Services
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Mes Services",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: expertises.isEmpty
                    ? const Text(
                        "Aucun service défini",
                        style: TextStyle(
                          fontStyle: FontStyle.italic,
                          color: Colors.grey,
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: expertises
                            .map(
                              (e) => Chip(
                                label: Text(e),
                                backgroundColor: primaryColor.withOpacity(0.1),
                                labelStyle: TextStyle(color: primaryColor),
                              ),
                            )
                            .toList(),
                      ),
              ),

              const SizedBox(height: 24),

              // Localisation
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  "Ma Zone",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.location_on, color: primaryColor),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              address.isEmpty ? "Non définie" : address,
                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isUpdatingLocation
                              ? null
                              : _updateLocation,
                          icon: _isUpdatingLocation
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.my_location),
                          label: Text(
                            _isUpdatingLocation
                                ? "Actualisation..."
                                : "Actualiser ma position",
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // Galerie
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                      children: [
                        const TextSpan(text: "Galerie de travaux "),
                        TextSpan(
                          text: "(${additionalPhotos.length}/5)",
                          style: const TextStyle(
                            color: Colors.grey,
                            fontWeight: FontWeight.normal,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _uploadAdditionalPhoto,
                    icon: const Icon(Icons.add_a_photo),
                    color: primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (additionalPhotos.isEmpty)
                Container(
                  height: 100,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: const Center(
                    child: Text(
                      "Ajoutez des photos de vos travaux",
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 120,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: additionalPhotos.length,
                    itemBuilder: (context, index) {
                      final imgUrl = additionalPhotos[index];
                      return Stack(
                        children: [
                          Container(
                            margin: const EdgeInsets.only(right: 12),
                            width: 120,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              image: DecorationImage(
                                image: imgUrl.startsWith('http')
                                    ? NetworkImage(imgUrl)
                                    : MemoryImage(base64Decode(imgUrl))
                                          as ImageProvider,
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            right: 16,
                            top: 4,
                            child: InkWell(
                              onTap: () => _deleteAdditionalPhoto(imgUrl),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

              const SizedBox(height: 24),

              // 5. SECTION AVIS (Nouveau)
              _buildReviewsSection(),

              const SizedBox(height: 24),
            ],

            // 6. BOUTONS ACTION
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (mounted)
                    Navigator.pushReplacementNamed(context, '/login');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[50],
                  foregroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  elevation: 0,
                ),
                icon: const Icon(Icons.logout),
                label: const Text("Se déconnecter"),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoCard(
    String label,
    String value,
    IconData icon,
    VoidCallback onEdit,
  ) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: primaryColor, size: 20),
        ),
        title: Text(
          label,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        subtitle: Text(
          value.isEmpty ? "Non renseigné" : value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.edit_outlined, size: 20, color: Colors.grey),
          onPressed: onEdit,
        ),
      ),
    );
  }
}
