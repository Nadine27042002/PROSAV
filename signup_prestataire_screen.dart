import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

class SignupPrestataireScreen extends StatefulWidget {
  const SignupPrestataireScreen({super.key});

  @override
  State<SignupPrestataireScreen> createState() =>
      _SignupPrestataireScreenState();
}

class _SignupPrestataireScreenState extends State<SignupPrestataireScreen> {
  final _formKey = GlobalKey<FormState>();

  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _rcCtrl = TextEditingController();
  final _nifCtrl = TextEditingController();
  final _aiCtrl = TextEditingController();

  bool _isEntreprise = false;
  bool _isLoading = false;

  String? _base64Cv;
  String? _cvFileName;

  List<File> _workPhotos = [];

  Position? _currentPosition;
  String? _currentAddress;
  bool _isGettingLocation = false;

  final List<String> _allSpecialties = [
    'Électricité Bâtiment',
    'Électricité Industries',
    'Caméra Surveillance',
    'Système Alertes',
    'Détection Incendie',
    'Réseaux Informatiques',
    'Informatique',
    'Développement Web/Mobile',
  ];
  final List<String> _selectedSpecialties = [];

  final ImagePicker _picker = ImagePicker();

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _rcCtrl.dispose();
    _nifCtrl.dispose();
    _aiCtrl.dispose();
    super.dispose();
  }

  // Sélection CV (PDF → base64)
  Future<void> _pickCV() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: false,
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;

      if (file.size > 650 * 1024) {
        _showSnackBar(
          "CV trop volumineux (max ~650 Ko conseillé)",
          Colors.orange,
        );
        return;
      }

      String? base64Str;
      if (file.bytes != null) {
        base64Str = base64Encode(file.bytes!);
      } else if (file.path != null) {
        final bytes = await File(file.path!).readAsBytes();
        base64Str = base64Encode(bytes);
      }

      if (base64Str == null || base64Str.isEmpty) return;

      debugPrint("✅ CV converti en Base64: ${file.name}");

      setState(() {
        _cvFileName = file.name;
        _base64Cv = base64Str;
      });
    } catch (e) {
      _showSnackBar("Erreur lors de la sélection du CV", Colors.red);
    }
  }

  // Photos travaux
  Future<void> _pickWorkPhotos() async {
    if (_workPhotos.length >= 5) {
      _showSnackBar("Vous avez atteint la limite de 5 photos.", Colors.orange);
      return;
    }
    try {
      final List<XFile>? picked = await _picker.pickMultiImage(
        limit: 5,
        imageQuality:
            40, // Qualité ajustée pour s'assurer que les photos passent
      );

      if (picked == null || picked.isEmpty) return;

      setState(() {
        _workPhotos.addAll(picked.map((x) => File(x.path)));
        if (_workPhotos.length > 5) {
          _workPhotos = _workPhotos.sublist(0, 5);
          _showSnackBar(
            "Limite de 5 photos atteinte. Seules les premières ont été ajoutées.",
            Colors.orange,
          );
        }
      });
    } catch (e) {
      _showSnackBar("Erreur lors de la sélection des photos", Colors.red);
    }
  }

  // Conversion photos → base64 avec limite taille
  Future<List<String>> _convertPhotosToBase64() async {
    List<String> base64List = [];
    for (var file in _workPhotos) {
      try {
        final bytes = await file.readAsBytes();
        final base64 = base64Encode(bytes);
        base64List.add(base64); // On ajoute la photo quelle que soit sa taille
      } catch (e) {
        debugPrint("Photo ignorée : $e");
      }
    }
    return base64List;
  }

  // Localisation
  Future<void> _getCurrentLocation() async {
    setState(() => _isGettingLocation = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showSnackBar("Veuillez activer la localisation", Colors.orange);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      List<Placemark> places = await placemarkFromCoordinates(
        pos.latitude,
        pos.longitude,
      ).catchError((_) => []);

      String addr = places.isNotEmpty
          ? "${places.first.street ?? ''}, ${places.first.locality ?? ''}"
          : "GPS: ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}";

      setState(() {
        _currentPosition = pos;
        _currentAddress = addr;
      });
    } catch (e) {
      _showSnackBar("Erreur localisation", Colors.red);
    } finally {
      setState(() => _isGettingLocation = false);
    }
  }

  // ───────────────────────────────────────────────
  //                 INSCRIPTION
  // ───────────────────────────────────────────────
  Future<void> _signup() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedSpecialties.isEmpty) {
      _showSnackBar("Choisissez au moins une spécialité", Colors.red);
      return;
    }

    if (_currentPosition == null) {
      _showSnackBar("Veuillez définir votre localisation", Colors.red);
      return;
    }

    if (_base64Cv == null) {
      _showSnackBar("Veuillez sélectionner votre CV", Colors.red);
      return;
    }

    setState(() => _isLoading = true);

    try {
      debugPrint("🚀 Début inscription...");

      final photosBase64 = await _convertPhotosToBase64();

      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text.trim(),
          );

      final uid = credential.user!.uid;
      debugPrint("→ UID créé: $uid");

      final fcmToken = await FirebaseMessaging.instance.getToken();

      final userData = {
        'uid': uid,
        'type': 'prestataire',
        'status': 'pending',
        'email': _emailCtrl.text.trim(),
        'name': _nameCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'isEntreprise': _isEntreprise,
        'expertises': _selectedSpecialties,
        'latitude': _currentPosition!.latitude,
        'longitude': _currentPosition!.longitude,
        'address': _currentAddress,
        'cvBase64': _base64Cv,
        'cvFileName': _cvFileName,
        'cv': _base64Cv, // Ajout pour compatibilité avec l'ancien code admin
        'workPhotos': photosBase64,
        'fcmToken': fcmToken ?? '',
        'createdAt': FieldValue.serverTimestamp(),
        'locationUpdatedAt': FieldValue.serverTimestamp(),
      };

      if (_isEntreprise) {
        userData.addAll({
          'rc': _rcCtrl.text.trim(),
          'nif': _nifCtrl.text.trim(),
          'ai': _aiCtrl.text.trim(),
        });
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(userData);

      debugPrint("✅ Inscription réussie !");

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            title: const Text("Demande envoyée"),
            content: const Text(
              "Votre inscription est en attente de validation par l'administrateur.\n"
              "Vous recevrez une notification quand votre compte sera activé.",
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.pop(context);
                },
                child: const Text("OK"),
              ),
            ],
          ),
        );

        await Future.delayed(const Duration(seconds: 2));
        await FirebaseAuth.instance.signOut();
      }
    } catch (e, stack) {
      debugPrint("❌ Erreur inscription : $e");
      debugPrint("Stack : $stack");
      _showSnackBar("Erreur lors de l'envoi : ${e.toString()}", Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message), backgroundColor: color));
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: const Color(0xFFFF6B00)),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      filled: true,
      fillColor: Colors.white,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: Color(0xFF0066FF), width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          "Devenir Prestataire",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF1E2937),
          ),
        ),
        backgroundColor: const Color(0xFFF8FAFC),
        foregroundColor: const Color(0xFF1E2937),
        elevation: 0,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Technicien / Entreprise
              Container(
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.03),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isEntreprise = false),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: !_isEntreprise
                                ? const Color(0xFFFF6B00)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            "Technicien",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: !_isEntreprise
                                  ? Colors.white
                                  : Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _isEntreprise = true),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: _isEntreprise
                                ? const Color(0xFFFF6B00)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            "Entreprise",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: _isEntreprise
                                  ? Colors.white
                                  : Colors.grey[600],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              TextFormField(
                controller: _nameCtrl,
                decoration: _inputDecoration(
                  _isEntreprise ? "Nom de l'entreprise" : "Nom complet",
                  Icons.person_outline,
                ),
                validator: (v) => v!.trim().isEmpty ? 'Requis' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration("Email", Icons.email_outlined),
                validator: (v) => !v!.contains('@') ? 'Email invalide' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _passwordCtrl,
                obscureText: true,
                decoration: _inputDecoration(
                  "Mot de passe",
                  Icons.lock_outline,
                ),
                validator: (v) => v!.length < 6 ? 'Min 6 caractères' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: _inputDecoration("Téléphone", Icons.phone_outlined),
                validator: (v) => v!.trim().isEmpty ? 'Requis' : null,
              ),
              const SizedBox(height: 24),

              if (_isEntreprise) ...[
                const Text(
                  "Informations Légales",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _rcCtrl,
                  decoration: _inputDecoration("Registre de Commerce (RC)", Icons.business),
                  validator: (v) =>
                      _isEntreprise && v!.trim().isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nifCtrl,
                  decoration: _inputDecoration("Numéro d'Identification Fiscale (NIF)", Icons.receipt),
                  validator: (v) =>
                      _isEntreprise && v!.trim().isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _aiCtrl,
                  decoration: _inputDecoration("Article d'Imposition (AI)", Icons.description),
                  validator: (v) =>
                      _isEntreprise && v!.trim().isEmpty ? 'Requis' : null,
                ),
                const SizedBox(height: 24),
              ],

              // Localisation
              const Text(
                "Votre Localisation",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on, color: Color(0xFF1976D2)),
                        const Icon(Icons.location_on, color: Color(0xFFFF6B00)),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _currentAddress ?? "Non définie",
                            style: TextStyle(
                              color: _currentAddress == null
                                  ? Colors.grey[700]
                                  : Colors.black87,
                            ),
                          ),
                        ),
                        if (_isGettingLocation)
                          const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        else
                          IconButton(
                            icon: const Icon(
                              Icons.my_location,
                              color: Color(0xFF0066FF),
                            ),
                            onPressed: _getCurrentLocation,
                          ),
                      ],
                    ),
                    if (_currentPosition == null)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          "Cliquez sur la cible",
                          style: TextStyle(color: Colors.orange, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // CV
              const Text(
                "CV (PDF uniquement)",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: _pickCV,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.transparent),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _base64Cv != null
                            ? Icons.check_circle
                            : Icons.upload_file,
                        color: _base64Cv != null
                            ? Colors.green
                            : const Color(0xFFFF6B00),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _cvFileName ?? "Sélectionner CV (max ~650 Ko)",
                          style: TextStyle(
                            color: _base64Cv != null
                                ? Colors.green
                                : Colors.grey[700],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Photos
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Photos de vos travaux",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    "${_workPhotos.length}/5",
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ..._workPhotos.asMap().entries.map((e) {
                    return Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.file(
                            e.value,
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                          ),
                        ),
                        Positioned(
                          top: 0,
                          right: 0,
                          child: GestureDetector(
                            onTap: () =>
                                setState(() => _workPhotos.removeAt(e.key)),
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(
                                color: Colors.black54,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.close,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  }),
                  InkWell(
                    onTap: _pickWorkPhotos,
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[400]!),
                      ),
                      child: const Icon(
                        Icons.add_a_photo,
                        color: Colors.grey,
                        size: 32,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Spécialités
              const Text(
                "Vos Spécialités",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _allSpecialties.map((spec) {
                  final selected = _selectedSpecialties.contains(spec);
                  return FilterChip(
                    label: Text(
                      spec,
                      style: TextStyle(
                        color: selected ? Colors.white : Colors.black87,
                      ),
                    ),
                    selected: selected,
                    selectedColor: const Color(0xFFFF6B00),
                    onSelected: (sel) => setState(() {
                      sel
                          ? _selectedSpecialties.add(spec)
                          : _selectedSpecialties.remove(spec);
                    }),
                  );
                }).toList(),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _signup,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B00),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text(
                          "Envoyer la demande",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }
}
