import 'package:flutter/material.dart';
import 'dart:convert'; // Nécessaire pour base64Decode
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart'; // ← Ajouté pour ouvrir le PDF

class AdminValidationScreen extends StatelessWidget {
  const AdminValidationScreen({super.key});

  // Accepter / Refuser
  Future<void> _updateStatus(BuildContext context, String userId, String status) async {
    try {
      await FirebaseFirestore.instance.collection('users').doc(userId).update({
        'status': status,
        'validatedAt': FieldValue.serverTimestamp(),
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(status == 'approved' ? '✅ Compte approuvé et activé' : '❌ Compte refusé'),
            backgroundColor: status == 'approved' ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Validation des Comptes'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .where('type', isEqualTo: 'prestataire')
            .where('status', isEqualTo: 'pending')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Erreur: ${snapshot.error}'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 80, color: Colors.green[200]),
                  const SizedBox(height: 16),
                  const Text(
                    'Aucune demande en attente',
                    style: TextStyle(fontSize: 18, color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final userId = docs[index].id;
              return _buildRequestCard(context, userId, data);
            },
          );
        },
      ),
    );
  }

  Widget _buildRequestCard(BuildContext context, String userId, Map<String, dynamic> data) {
    final isEntreprise = data['isEntreprise'] == true;
    final name = data['name'] ?? 'Sans nom';
    final email = data['email'] ?? '';
    final date = (data['createdAt'] as Timestamp?)?.toDate();

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Chip(
                  avatar: Icon(isEntreprise ? Icons.business : Icons.person,
                      size: 16, color: isEntreprise ? Colors.orange[900] : Colors.blue[900]),
                  label: Text(isEntreprise ? 'Entreprise' : 'Technicien'),
                  backgroundColor: isEntreprise ? Colors.orange[100] : Colors.blue[100],
                  labelStyle: TextStyle(
                    color: isEntreprise ? Colors.orange[900] : Colors.blue[900],
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  date != null ? "Inscrit le ${date.day}/${date.month}/${date.year}" : "",
                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(email, style: TextStyle(color: Colors.grey[700])),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.visibility),
                    label: const Text('Voir Dossier'),
                    onPressed: () => _showDetailsDialog(context, userId, data),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showDetailsDialog(BuildContext context, String userId, Map<String, dynamic> data) {
    final isEntreprise = data['isEntreprise'] == true;
    final workPhotos = List<String>.from(data['workPhotos'] ?? []);
    final cvBase64 = (data['cvBase64'] ?? data['cv']) as String?; // Vérifie les deux clés
    final cvFileName = data['cvFileName'] as String?;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(data['name'] ?? 'Détails du dossier'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _sectionTitle('Informations de contact'),
                _infoRow(Icons.email, 'Email', data['email']),
                _infoRow(Icons.phone, 'Téléphone', data['phone']),
                _infoRow(Icons.location_on, 'Adresse', data['address']),

                if (isEntreprise) ...[
                  const SizedBox(height: 16),
                  _sectionTitle('Informations Légales'),
                  _infoRow(Icons.assignment, 'RC', data['rc']),
                  _infoRow(Icons.receipt, 'NIF', data['nif']),
                  _infoRow(Icons.description, 'AI', data['ai']),
                ],

                const SizedBox(height: 16),
                _sectionTitle('Spécialités'),
                Wrap(
                  spacing: 8,
                  children: (data['expertises'] as List<dynamic>? ?? [])
                      .map((e) => Chip(label: Text(e.toString()), backgroundColor: Colors.grey[200]))
                      .toList(),
                ),

                // ───────────────────────────────────────────────
                // AFFICHAGE DU CV (PDF base64)
                // ───────────────────────────────────────────────
                if (cvBase64 != null && cvBase64.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('CV (PDF)'),
                  ListTile(
                    leading: const Icon(Icons.picture_as_pdf, color: Colors.red, size: 36),
                    title: Text(cvFileName ?? 'CV du prestataire.pdf'),
                    subtitle: const Text("Cliquez pour ouvrir le PDF"),
                    trailing: const Icon(Icons.open_in_new, color: Colors.blue),
                    onTap: () async {
                      try {
                        final uri = Uri.parse('data:application/pdf;base64,$cvBase64');
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text("Impossible d'ouvrir le PDF")),
                          );
                        }
                      } catch (e) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Erreur ouverture PDF : $e")),
                        );
                      }
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  const Text("Aucun CV fourni", style: TextStyle(color: Colors.grey)),
                ],

                // ───────────────────────────────────────────────
                // AFFICHAGE DES PHOTOS (base64)
                // ───────────────────────────────────────────────
                if (workPhotos.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  _sectionTitle('Photos des travaux (${workPhotos.length})'),
                  const SizedBox(height: 12),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1,
                    ),
                    itemCount: workPhotos.length,
                    itemBuilder: (context, index) {
                      final base64 = workPhotos[index];
                      try {
                        final bytes = base64Decode(base64);
                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(
                            bytes,
                            fit: BoxFit.cover,
                            errorBuilder: (ctx, error, stack) => Container(
                              color: Colors.grey[300],
                              child: const Icon(Icons.broken_image, color: Colors.red),
                            ),
                          ),
                        );
                      } catch (e) {
                        return Container(
                          color: Colors.grey[300],
                          child: const Center(child: Icon(Icons.error, color: Colors.red)),
                        );
                      }
                    },
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  const Text("Aucune photo fournie", style: TextStyle(color: Colors.grey)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _updateStatus(context, userId, 'rejected').then((_) => Navigator.pop(ctx)),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('REFUSER'),
          ),
          ElevatedButton(
            onPressed: () => _updateStatus(context, userId, 'approved').then((_) => Navigator.pop(ctx)),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            child: const Text('ACCEPTER & ACTIVER'),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blueGrey),
        ),
      );

  Widget _infoRow(IconData icon, String label, String? value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(icon, size: 18, color: Colors.grey),
            const SizedBox(width: 8),
            Text("$label: ", style: const TextStyle(fontWeight: FontWeight.w500)),
            Expanded(child: Text(value ?? 'N/A')),
          ],
        ),
      );
}