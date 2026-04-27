import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

class SignupClientScreen extends StatefulWidget {
  const SignupClientScreen({super.key});

  @override
  State<SignupClientScreen> createState() => _SignupClientScreenState();
}

class _SignupClientScreenState extends State<SignupClientScreen> {
  final _formKey = GlobalKey<FormState>();

  // Couleurs du thème
  final Color _primaryColor = const Color(0xFF0066FF);
  final Color _accentColor = const Color(0xFF0066FF);
  final Color _textColor = const Color(0xFF1A1A1A);

  // Contrôleurs
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _rcCtrl = TextEditingController();
  final _serviceCtrl = TextEditingController(); // pour entreprise

  // États
  bool _isEntreprise = false;
  bool _isLoading = false;
  bool _isGettingLocation = false;

  // Logo (optionnel - à décommenter si tu veux l'implémenter maintenant)
  File? _logoFile;
  final ImagePicker _picker = ImagePicker();

  // Localisation
  String? _address;
  double? _latitude;
  double? _longitude;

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
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _rcCtrl.dispose();
    _serviceCtrl.dispose();
    super.dispose();
  }

  // ────────────────────────────────────────────────
  // 1. Sélection logo (optionnel)
  // ────────────────────────────────────────────────
  Future<void> _pickLogo() async {
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery);
      if (picked != null && mounted) {
        setState(() => _logoFile = File(picked.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors de la sélection : $e')),
        );
      }
    }
  }

  // ────────────────────────────────────────────────
  // 2. Obtenir la localisation
  // ────────────────────────────────────────────────
  Future<void> _getLocation() async {
    setState(() => _isGettingLocation = true);

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Permission de localisation refusée');
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw Exception(
          'Permission refusée définitivement – activez-la dans les paramètres',
        );
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      List<Placemark> placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (mounted) {
        setState(() {
          _latitude = position.latitude;
          _longitude = position.longitude;
          _address = placemarks.isNotEmpty
              ? "${placemarks.first.street}, ${placemarks.first.locality}, ${placemarks.first.country}"
              : "Position : ${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}";
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur localisation : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isGettingLocation = false);
    }
  }

  // ────────────────────────────────────────────────
  // 3. Inscription
  // ────────────────────────────────────────────────
  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;

    if (_address == null || _latitude == null || _longitude == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Veuillez obtenir votre localisation'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    // Optionnel : forcer logo pour entreprise
    if (_isEntreprise /* && _logoFile == null */ ) {
      // Décommente la ligne ci-dessus si tu veux obliger le logo
      // ScaffoldMessenger... showSnackBar('Logo requis pour entreprise');
      // return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Création compte Auth
      final credential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailCtrl.text.trim(),
            password: _passwordCtrl.text.trim(),
          );

      final uid = credential.user!.uid;

      // 2. Préparation données Firestore
      final userData = <String, dynamic>{
        'uid': uid,
        'type': 'client',
        'isEntreprise': _isEntreprise,
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim(),
        'address': _address,
        'latitude': _latitude,
        'longitude': _longitude,
        'locationUpdatedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      };

      if (_isEntreprise) {
        userData.addAll({
          'rc': _rcCtrl.text.trim(),
          'service': _serviceCtrl.text.trim(),
          // 'logoUrl': await _uploadLogo(uid),   ← à implémenter plus tard avec Firebase Storage
        });
      }

      // 3. Sauvegarde Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .set(userData);

      await _saveDeviceToken(uid); // Sauvegarder le token FCM
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Inscription réussie !'),
          backgroundColor: Colors.green,
        ),
      );

      // Redirection (adapte selon ton flux : home, login, etc.)
      Navigator.pop(context); // ou pushReplacementNamed('/home')
    } on FirebaseAuthException catch (e) {
      String msg = 'Erreur inconnue';

      if (e.code == 'weak-password') {
        msg = 'Le mot de passe est trop court. Utilisez au moins 6 caractères.';
      } else if (e.code == 'email-already-in-use') {
        msg = 'Cet email appartient déjà à un compte existant. Essayez de vous connecter.';
      } else if (e.code == 'invalid-email') {
        msg = 'L\'adresse email n\'est pas valide.';
      } else if (e.code == 'network-request-failed') {
        msg = 'Problème de connexion. Vérifiez votre accès internet.';
      } else {
        msg = 'Une erreur est survenue lors de l\'inscription. Veuillez réessayer.';
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur inattendue : $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ────────────────────────────────────────────────
  // 4. Sauvegarder le Device Token FCM
  // ────────────────────────────────────────────────
  Future<void> _saveDeviceToken(String uid) async {
    String? fcmToken = await FirebaseMessaging.instance.getToken();
    if (fcmToken != null) {
      await FirebaseFirestore.instance.collection('users').doc(uid).update({
        'fcmToken': fcmToken,
      }).catchError((e) {
        debugPrint('Erreur lors de la sauvegarde du token FCM: $e');
      });
      debugPrint('FCM Token sauvegardé pour $uid: $fcmToken');
    }
  }

  // Widget pour les cartes de type de compte (Particulier / Entreprise)
  Widget _buildAccountTypeCard(String title, bool isEntrepriseType) {
    final isSelected = _isEntreprise == isEntrepriseType;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _isEntreprise = isEntrepriseType),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? _primaryColor : Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: _primaryColor.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [],
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey[600],
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // En-tête
                Text(
                  "Créer un compte",
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: _textColor,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "Rejoignez-nous en tant que client",
                  style: TextStyle(fontSize: 16, color: Colors.grey[600]),
                ),
                const SizedBox(height: 32),

                // Sélecteur Type de Compte
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Row(
                    children: [
                      _buildAccountTypeCard("Particulier", false),
                      _buildAccountTypeCard("Entreprise", true),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Champ Nom
                TextFormField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  decoration: _inputDecoration(
                    _isEntreprise ? "Nom de l'entreprise" : "Nom complet",
                    Icons.person_outline,
                  ),
                  validator: (v) => (v?.trim().isEmpty ?? true)
                      ? 'Ce champ est requis'
                      : null,
                ),
                const SizedBox(height: 16),

                // Champ Email
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: _inputDecoration('Email', Icons.email_outlined),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Requis';
                    if (!v.contains('@') || !v.contains('.')) {
                      return 'Email invalide';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                // Champ Téléphone
                TextFormField(
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: _inputDecoration(
                    'Téléphone',
                    Icons.phone_outlined,
                  ),
                  validator: (v) =>
                      (v?.length ?? 0) < 9 ? 'Numéro invalide' : null,
                ),
                const SizedBox(height: 16),

                // Champs spécifiques Entreprise
                if (_isEntreprise) ...[
                  TextFormField(
                    controller: _rcCtrl,
                    decoration: _inputDecoration(
                      'Registre de Commerce (RC)',
                      Icons.business,
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? 'Requis pour entreprise'
                        : null,
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _serviceCtrl,
                    decoration: _inputDecoration(
                      'Service proposé',
                      Icons.work_outline,
                    ),
                    validator: (v) => (v?.trim().isEmpty ?? true)
                        ? 'Requis pour entreprise'
                        : null,
                  ),
                  const SizedBox(height: 16),
                ],

                // Section Localisation
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey[200]!),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.03),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      if (_address != null) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.location_on, color: _accentColor),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _address!,
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: _textColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                      ],
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _isGettingLocation ? null : _getLocation,
                          icon: _isGettingLocation
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(Icons.my_location, color: _accentColor),
                          label: Text(
                            _address == null
                                ? 'Obtenir ma position'
                                : 'Mettre à jour la position',
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _accentColor,
                            side: BorderSide(color: _accentColor),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Champ Mot de passe
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: _inputDecoration(
                    'Mot de passe',
                    Icons.lock_outline,
                  ),
                  validator: (v) =>
                      (v?.length ?? 0) < 6 ? 'Minimum 6 caractères' : null,
                ),
                const SizedBox(height: 32),

                // Bouton S'inscrire
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _signUp,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      backgroundColor: _primaryColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 2,
                      shadowColor: _primaryColor.withOpacity(0.4),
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
                            "S'INSCRIRE",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 24),

                // Lien de connexion
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Déjà un compte ? ",
                      style: TextStyle(color: Colors.grey[700]),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text(
                        "Se connecter",
                        style: TextStyle(
                          color: _accentColor,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
