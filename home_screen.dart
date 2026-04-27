import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'my_jobs_screen.dart';
import 'profile_screen.dart';
import 'post_job_screen.dart'; // Assurez-vous d'avoir ce fichier ou créez-le
import 'map_jobs_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final User? user = FirebaseAuth.instance.currentUser;

  // Couleurs modernes (Thème Yassir-like)
  final Color _primaryBlue = const Color(0xFF0066FF);
  final Color _bgLight = const Color(0xFFF8FAFC);
  final Color _textDark = const Color(0xFF1E2937);

  // Liste des services
  final List<Map<String, dynamic>> _services = [
    {
      'name': 'Électricité Industrielle',
      'icon': Icons.lightbulb,
      'color': Colors.amber,
    },
    {
      'name': 'Électricité Bâtiment',
      'icon': Icons.water_drop,
      'color': Colors.blue,
    },
    {
      'name': 'Caméra Surveillance',
      'icon': Icons.videocam,
      'color': Colors.cyan,
    },
    {
      'name': 'Système Alertes',
      'icon': Icons.warning_amber_outlined,
      'color': Colors.purple,
    },
    {
      'name': 'Détection Incendie',
      'icon': Icons.local_fire_department,
      'color': Colors.pink,
    },
    {
      'name': 'Réseaux Informatiques',
      'icon': Icons.router,
      'color': Colors.green,
    },
    {
      'name': 'Reparation Informatique',
      'icon': Icons.build_circle,
      'color': Colors.orange,
    },
    {
      'name': 'Développement Web/Mobile',
      'icon': Icons.code,
      'color': Colors.grey,
    },
  ];

  @override
  Widget build(BuildContext context) {
    // Les écrans correspondants aux onglets
    final List<Widget> pages = [
      _buildHomeTab(),
      const MapJobsScreen(),
      const MyJobsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: _bgLight,
      body: pages[_currentIndex],

      // BARRE DE NAVIGATION MODERNE
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          child: BottomNavigationBar(
            currentIndex: _currentIndex,
            onTap: (index) => setState(() => _currentIndex = index),
            backgroundColor: Colors.white,
            selectedItemColor: _primaryBlue,
            unselectedItemColor: Colors.grey[400],
            showUnselectedLabels: true,
            type: BottomNavigationBarType.fixed,
            elevation: 0,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.home_rounded),
                label: 'Accueil',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.map_rounded),
                label: 'Carte',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.assignment_rounded),
                label: 'Mes demandes',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_rounded),
                label: 'Profil',
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- ONGLET ACCUEIL ---
  Widget _buildHomeTab() {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // En-tête dynamique (Bonjour + Avatar Base64 cliquable)
            StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(user?.uid)
                  .snapshots(),
              builder: (context, snapshot) {
                String displayName = 'Utilisateur';
                String? photoBase64;

                if (snapshot.hasData && snapshot.data!.exists) {
                  final data = snapshot.data!.data() as Map<String, dynamic>?;
                  displayName = data?['name'] ?? 'Utilisateur';
                  photoBase64 = data?['photoUrl'];
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Bonjour,",
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayName,
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: _textDark,
                          ),
                        ),
                      ],
                    ),
                    GestureDetector(
                      onTap: () => Navigator.pushNamed(context, '/profile'),
                      child: CircleAvatar(
                        radius: 26,
                        backgroundColor: _primaryBlue.withOpacity(0.1),
                        backgroundImage:
                            photoBase64 != null && photoBase64.isNotEmpty
                            ? (photoBase64.startsWith('http')
                                  ? NetworkImage(photoBase64)
                                  : MemoryImage(base64Decode(photoBase64))
                                        as ImageProvider)
                            : null,
                        child: (photoBase64 == null || photoBase64.isEmpty)
                            ? Text(
                                displayName.isNotEmpty
                                    ? displayName[0].toUpperCase()
                                    : '?',
                                style: TextStyle(
                                  color: _primaryBlue,
                                  fontWeight: FontWeight.bold,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),

            // Bannière Promo / Info
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [_primaryBlue, const Color(0xFF448AFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: _primaryBlue.withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    "Trouvez un expert",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    "Sélectionnez un service ci-dessous pour commencer vos travaux.",
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Grille des Services
            Text(
              "Nos Services",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _textDark,
              ),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              physics: const NeverScrollableScrollPhysics(),
              shrinkWrap: true,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2, // 2 colonnes
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1.1,
              ),
              itemCount: _services.length,
              itemBuilder: (context, index) {
                final service = _services[index];
                return _buildServiceCard(
                  service['name'],
                  service['icon'],
                  service['color'],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // Widget Carte Service
  Widget _buildServiceCard(String name, IconData icon, Color color) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PostJobScreen(category: name),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 32),
            ),
            const SizedBox(height: 12),
            Text(
              name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: _textDark,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
