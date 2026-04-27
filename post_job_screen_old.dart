// lib/screens/post_job_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';

class PostJobScreen extends StatefulWidget {
  const PostJobScreen({super.key});

  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _descriptionCtrl = TextEditingController();

  bool _isLoading = false;

  // Photos
  final ImagePicker _picker = ImagePicker();
  final List<File> _selectedImages = [];
  final int _maxImages = 5;

  // Localisation
  Position? _currentPosition;
  bool _gettingLocation = false;
  String _locationMessage = 'Localisation non activée';

  // Catégories
  final List<String> categories = [
    'Électricité Bâtiment',
    'Électricité Industrielle',
    'Caméra Surveillance',
    'Système Alarmes',
    'Détection Incendie',
    'Réseaux Informatiques et telephonique',
    ' Reparation Informatique',
    'Développement Web/Mobile',
  ];

  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    // Valeur par défaut si passée depuis HomeScreen
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final String? passedCategory =
          ModalRoute.of(context)?.settings.arguments as String?;
      if (passedCategory != null && categories.contains(passedCategory)) {
        setState(() => _selectedCategory = passedCategory);
      }
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    super.dispose();
  }

  // Sélectionner photos
  Future<void> _pickImages() async {
    if (_selectedImages.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Maximum $_maxImages photos'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    try {
      final List<XFile> images = await _picker.pickMultiImage(
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (images.isEmpty) return;

      setState(() {
        for (var image in images) {
          if (_selectedImages.length < _maxImages) {
            _selectedImages.add(File(image.path));
          }
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur photos'), backgroundColor: Colors.red),
      );
    }
  }

  // Supprimer photo
  void _removeImage(int index) {
    setState(() => _selectedImages.removeAt(index));
  }

  // Récupérer localisation
  Future<void> _getCurrentLocation() async {
    setState(() => _gettingLocation = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Activez la localisation'),
            backgroundColor: Colors.orange,
          ),
        );
        setState(() => _gettingLocation = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Permission refusée'),
              backgroundColor: Colors.red,
            ),
          );
          setState(() => _gettingLocation = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Permission refusée définitivement'),
            backgroundColor: Colors.red,
          ),
        );
        setState(() => _gettingLocation = false);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
        _locationMessage = 'Localisation obtenue ✅';
        _gettingLocation = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Localisation activée'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      setState(() => _gettingLocation = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur localisation'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // Upload photos
  Future<List<String>> _uploadImages(String jobId) async {
    List<String> urls = [];
    for (int i = 0; i < _selectedImages.length; i++) {
      try {
        final ref = FirebaseStorage.instance.ref().child(
          'job_photos/$jobId/photo_$i.jpg',
        );
        await ref.putFile(_selectedImages[i]);
        urls.add(await ref.getDownloadURL());
      } catch (e) {
        debugPrint('Erreur upload photo $i : $e');
      }
    }
    return urls;
  }

  // Soumettre la demande (version sécurisée)
  Future<void> _submitJob() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Remplissez tous les champs obligatoires'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Choisissez une catégorie'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final userDocSnap = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();

      if (!userDocSnap.exists) {
        throw Exception('Profil introuvable');
      }

      final userData = userDocSnap.data() as Map<String, dynamic>;

      // Nom sécurisé
      String clientName = 'Utilisateur';
      if (userData['name'] != null &&
          userData['name'].toString().trim().isNotEmpty) {
        clientName = userData['name'].toString().trim();
      } else if (user.email != null && user.email!.isNotEmpty) {
        clientName = user.email!.split('@')[0];
      }

      // Créer la demande
      final docRef = await FirebaseFirestore.instance.collection('jobs').add({
        'title': _titleCtrl.text.trim(),
        'description': _descriptionCtrl.text.trim(),
        'category': _selectedCategory,
        'status': 'pending_admin',
        'clientId': user.uid,
        'clientName': clientName,
        'clientEmail': user.email ?? '',
        'photos': [],
        'latitude': _currentPosition?.latitude,
        'longitude': _currentPosition?.longitude,
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Upload photos
      List<String> photoUrls = [];
      if (_selectedImages.isNotEmpty) {
        photoUrls = await _uploadImages(docRef.id);
        await docRef.update({'photos': photoUrls});
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Demande publiée ! En attente admin'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context);
    } catch (e) {
      debugPrint('Erreur publication: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Publier une demande'),
        backgroundColor: const Color(0xFF673AB7),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Titre
              const Text(
                'Décrivez votre besoin',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1F2937),
                ),
              ),
              const SizedBox(height: 24),

              // Titre
              TextFormField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: 'Titre',
                  hintText: 'Ex : Installation caméra',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                validator: (v) => v!.isEmpty ? 'Obligatoire' : null,
              ),
              const SizedBox(height: 20),

              // Description
              TextFormField(
                controller: _descriptionCtrl,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'Description',
                  hintText: 'Expliquez votre besoin...',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                validator: (v) => v!.isEmpty ? 'Obligatoire' : null,
              ),
              const SizedBox(height: 20),

              // Catégorie
              DropdownButtonFormField<String>(
                value: _selectedCategory,
                decoration: InputDecoration(
                  labelText: 'Catégorie',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                items: categories
                    .map(
                      (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _selectedCategory = value),
                validator: (v) => v == null ? 'Choisissez une catégorie' : null,
              ),
              const SizedBox(height: 32),

              // Photos
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Photos (max 5)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${_selectedImages.length}/5',
                          style: const TextStyle(color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _selectedImages.length < _maxImages
                          ? _pickImages
                          : null,
                      icon: const Icon(
                        Icons.add_photo_alternate,
                        color: Color(0xFF673AB7),
                      ),
                      label: Text(
                        'Ajouter photos',
                        style: TextStyle(
                          color: _selectedImages.length < _maxImages
                              ? const Color(0xFF673AB7)
                              : Colors.grey,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(
                          color: _selectedImages.length < _maxImages
                              ? const Color(0xFF673AB7)
                              : Colors.grey,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 20,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_selectedImages.isNotEmpty)
                      SizedBox(
                        height: 100,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          itemCount: _selectedImages.length,
                          itemBuilder: (context, index) {
                            return Stack(
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(right: 12),
                                  width: 100,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: Colors.grey.shade300,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      _selectedImages[index],
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: -8,
                                  right: 4,
                                  child: IconButton(
                                    icon: const Icon(
                                      Icons.cancel,
                                      color: Colors.red,
                                      size: 28,
                                    ),
                                    onPressed: () => _removeImage(index),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 32),

              // Localisation
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _currentPosition != null
                      ? Colors.green.shade50
                      : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _currentPosition != null
                        ? Colors.green.shade300
                        : Colors.orange.shade300,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.location_on,
                          color: _currentPosition != null
                              ? Colors.green
                              : Colors.orange,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _currentPosition != null
                                ? 'Localisation activée'
                                : 'Activez la localisation',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: _currentPosition != null
                                  ? Colors.green.shade800
                                  : Colors.orange.shade800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _currentPosition != null
                          ? 'Techniciens proches notifiés'
                          : 'Recommandé pour plus de visibilité',
                      style: TextStyle(
                        color: _currentPosition != null
                            ? Colors.green.shade700
                            : Colors.orange.shade700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _gettingLocation
                            ? null
                            : _getCurrentLocation,
                        icon: _gettingLocation
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                _currentPosition != null
                                    ? Icons.refresh
                                    : Icons.my_location,
                              ),
                        label: Text(
                          _gettingLocation
                              ? 'En cours...'
                              : _currentPosition != null
                              ? 'Actualiser'
                              : 'Activer localisation',
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _currentPosition != null
                              ? Colors.green
                              : Colors.orange,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 40),

              // Bouton Publier
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submitJob,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF673AB7),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 3,
                          ),
                        )
                      : const Text(
                          'Publier la demande',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
