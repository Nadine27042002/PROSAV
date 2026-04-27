import 'package:flutter/material.dart';
import 'dart:convert'; // Nécessaire pour décoder les images Base64
import 'dart:io';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_application_1/rating_dialog.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:path_provider/path_provider.dart';
import 'package:open_file/open_file.dart';
import 'login_screen.dart'; // Import du nouvel écran de login
import 'rating_dialog.dart';

class MyJobsScreen extends StatefulWidget {
  final bool isTechnician;
  const MyJobsScreen({super.key, this.isTechnician = false});

  @override
  State<MyJobsScreen> createState() => _MyJobsScreenState();
}

class _MyJobsScreenState extends State<MyJobsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final User? currentUser = FirebaseAuth.instance.currentUser;

  String technicianName = '';
  List<String> technicianSpecialties = [];
  Position? _technicianPosition;
  StreamSubscription<QuerySnapshot>? _notifSubscription;

  final FlutterLocalNotificationsPlugin _notificationsPlugin =
      FlutterLocalNotificationsPlugin();

  // Variable locale pour gérer le mode (Client vs Technicien) dynamiquement
  late bool _isTechnicianMode;

  @override
  void initState() {
    super.initState();
    _isTechnicianMode = widget.isTechnician;

    // Initialisation du contrôleur (sera recréé si le type change)
    _initTabController();

    if (currentUser != null) {
      _checkUserTypeAndSetup(); // Vérification automatique du type
      _listenForNotifications();
      _setupFCM(); // Configuration des notifications Push
    }

    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initSettings = InitializationSettings(
      android: androidInit,
    );
    _notificationsPlugin.initialize(
      initSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        _handleNotificationTap(response.payload);
      },
    );
  }

  // --- CONFIGURATION NOTIFICATIONS PUSH (FCM) ---
  Future<void> _setupFCM() async {
    // 1. Demander la permission (Obligatoire pour Android 13+ et iOS)
    NotificationSettings settings = await FirebaseMessaging.instance.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. Récupérer l'adresse du téléphone (Token)
      String? token = await FirebaseMessaging.instance.getToken();
      
      // 3. Sauvegarder ce token dans le profil utilisateur Firestore
      if (token != null && currentUser != null) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(currentUser!.uid)
            .update({'fcmToken': token});
      }
    }
  }

  void _initTabController() {
    _tabController = TabController(
      length: _isTechnicianMode ? 2 : 1,
      vsync: this,
    );
  }

  Future<void> _checkUserTypeAndSetup() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();

      if (doc.exists && mounted) {
        final type = doc.data()?['type'];
        final bool isTech = type == 'prestataire';

        // Si le mode actuel ne correspond pas au profil Firestore, on met à jour
        if (isTech != _isTechnicianMode) {
          setState(() {
            _isTechnicianMode = isTech;
            // On doit recréer le TabController car le nombre d'onglets change.
            _tabController.dispose();
            _initTabController();
          });
        }

        if (_isTechnicianMode) {
          _loadTechnicianProfile();
          _getTechnicianLocation();
        }
      }
    } catch (e) {
      debugPrint('Erreur vérification type utilisateur: $e');
    }
  }

  Future<void> _getTechnicianLocation() async {
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }

      if (permission == LocationPermission.deniedForever) return;

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      setState(() => _technicianPosition = position);
    } catch (e) {
      debugPrint('❌ Erreur localisation : $e');
    }
  }

  double? _calculateDistance(double? lat1, double? lon1) {
    if (lat1 == null || lon1 == null || _technicianPosition == null)
      return null;

    return Geolocator.distanceBetween(
          _technicianPosition!.latitude,
          _technicianPosition!.longitude,
          lat1,
          lon1,
        ) /
        1000;
  }

  Future<void> _loadTechnicianProfile() async {
    if (currentUser == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();
      if (!mounted) return;
      if (doc.exists) {
        final data = doc.data()!;
        final String name = data['name'] ?? '';
        setState(() {
          technicianName = name.isNotEmpty
              ? name
              : (currentUser!.email?.split('@')[0] ?? 'Technicien');
          technicianSpecialties = List<String>.from(data['expertises'] ?? []);
        });
      }
    } catch (e) {
      debugPrint('Erreur profil : $e');
    }
  }

  @override
  void dispose() {
    _notifSubscription?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  void _listenForNotifications() {
    _notifSubscription = FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: currentUser!.uid)
        .where('read', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
          for (var change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final data = change.doc.data() as Map<String, dynamic>;
              _showLocalNotification(data, change.doc.id);
            }
          }
        });
  }

  Future<void> _showLocalNotification(
    Map<String, dynamic> data,
    String docId,
  ) async {
    // Marquer comme lu pour ne pas notifier en boucle
    await FirebaseFirestore.instance
        .collection('notifications')
        .doc(docId)
        .update({'read': true});

    await _notificationsPlugin.show(
      docId.hashCode,
      data['title'] ?? 'Nouvelle notification',
      data['body'] ?? 'Vous avez une nouvelle demande',
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'techmarket_channel',
          'TechMarket Notifications',
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      payload: data['jobId'],
    );
  }

  void _handleNotificationTap(String? jobId) {
    if (jobId != null && _isTechnicianMode && mounted) {
      // Basculer vers l'onglet "Nouvelles" pour voir la demande
      _tabController.animateTo(0);
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'pending_admin':
        return const Color(0xFF1976D2);
      case 'pending_client_confirmation':
        return Colors.amber;
      case 'pending_proposal_approval':
        return Colors.deepPurple;
      case 'ouverte':
        return Colors.blue;
      case 'en_cours':
        return Colors.orange;
      case 'terminée':
        return Colors.green;
      case 'refusée':
        return Colors.red;
      case 'rejected_admin':
        return Colors.deepOrange;
      default:
        return Colors.grey;
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'pending_admin':
        return 'En attente admin';
      case 'pending_client_confirmation':
        return 'Confirmez le prix';
      case 'pending_proposal_approval':
        return 'Proposition reçue';
      case 'ouverte':
        return 'Ouverte';
      case 'en_cours':
        return 'En cours';
      case 'terminée':
        return 'Terminée';
      case 'refusée':
        return 'Refusée';
      case 'rejected_admin':
        return 'Rejetée par admin';
      default:
        return 'Inconnu';
    }
  }

  Future<void> _acceptJob(
    String jobId,
    String clientName,
    String clientId,
  ) async {
    try {
      await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
        'status': 'en_cours',
        'acceptedBy': currentUser!.uid,
        'acceptedByName': technicianName,
        'acceptedAt': FieldValue.serverTimestamp(),
      });

      final chatId = _generateChatId(currentUser!.uid, clientId);

      final chatDoc = await FirebaseFirestore.instance
          .collection('chats')
          .doc(chatId)
          .get();

      if (!chatDoc.exists) {
        await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
          'participants': [currentUser!.uid, clientId],
          'participantNames': {
            currentUser!.uid: technicianName,
            clientId: clientName,
          },
          'lastMessage': '',
          'lastMessageTime': FieldValue.serverTimestamp(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      // Envoyer une notification au client
      try {
        await FirebaseFirestore.instance.collection('notifications').add({
          'userId': clientId,
          'title': 'Demande acceptée',
          'body': 'Le technicien $technicianName a accepté votre demande.',
          'read': false,
          'createdAt': FieldValue.serverTimestamp(),
          'type': 'job_accepted',
          'jobId': jobId,
        });
      } catch (e) {
        debugPrint('⚠️ Erreur envoi notification (ignorée pour la suite) : $e');
      }

      await _notificationsPlugin.show(
        0,
        'Demande acceptée !',
        'Vous avez accepté la demande de $clientName',
        NotificationDetails(
          android: AndroidNotificationDetails(
            'techmarket_channel',
            'TechMarket Notifications',
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            playSound: true,
            enableVibration: true,
          ),
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Demande acceptée !'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pushNamed(
          context,
          '/chat_conversation',
          arguments: {
            'chatId': chatId,
            'otherName': clientName,
            'otherUserId': clientId,
          },
        );
      }
    } catch (e) {
      debugPrint('❌ Erreur acceptation : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  String _generateChatId(String uid1, String uid2) {
    final List<String> ids = [uid1, uid2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Future<void> _refuseJob(String jobId) async {
    try {
      await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
        'status': 'refusée',
        'refusedBy': currentUser!.uid,
        'refusedByName': technicianName,
        'refusedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('❌ Demande refusée'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Erreur refus : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _confirmJobPrice(String jobId, String jobTitle) async {
    try {
      await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
        'status': 'ouverte', // Maintenant visible pour les techniciens
        'clientConfirmedAt': FieldValue.serverTimestamp(),
      });

      // Notifier tous les techniciens
      try {
        // Récupérer tous les utilisateurs de type "prestataire"
        final techniciansSnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('type', isEqualTo: 'prestataire')
            .get();

        if (techniciansSnapshot.docs.isNotEmpty) {
          final batch = FirebaseFirestore.instance.batch();

          for (var doc in techniciansSnapshot.docs) {
            final notifRef = FirebaseFirestore.instance
                .collection('notifications')
                .doc();
            batch.set(notifRef, {
              'userId': doc.id,
              'title': 'Nouvelle Demande',
              'body':
                  'Le client a validé la demande "$jobTitle". Elle est maintenant disponible !',
              'read': false,
              'createdAt': FieldValue.serverTimestamp(),
              'type': 'new_job',
              'jobId': jobId,
            });
          }

          await batch.commit();
        }
      } catch (e) {
        debugPrint('⚠️ Erreur notification techniciens : $e');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              '✅ Prix confirmé ! La demande est visible par les techniciens.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('❌ Erreur confirmation prix : $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur : $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _completeJob(
    String jobId,
    String technicianName,
    Map<String, dynamic> jobData,
  ) async {
    showDialog(
      context: context,
      builder: (context) => RatingDialog(
        technicianName: technicianName,
        onSubmit: (rating, comment) async {
          try {
            // 1. Mettre à jour le statut du job (Prioritaire)
            await FirebaseFirestore.instance
                .collection('jobs')
                .doc(jobId)
                .update({
                  'status': 'terminée',
                  'completedBy': currentUser!.uid,
                  'completedByName': currentUser!.displayName ?? 'Client',
                  'completedAt': FieldValue.serverTimestamp(),
                });

            // Afficher la notification locale au client
            await _notificationsPlugin.show(
              1,
              'Demande terminée !',
              'Vous avez marqué la demande traitée par $technicianName comme terminée.',
              NotificationDetails(
                android: AndroidNotificationDetails(
                  'techmarket_channel',
                  'TechMarket Notifications',
                  importance: Importance.max,
                  priority: Priority.high,
                  icon: '@mipmap/ic_launcher',
                  playSound: true,
                  enableVibration: true,
                ),
              ),
            );

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ Travail terminé !'),
                  backgroundColor: Colors.green,
                ),
              );
            }

            // Mettre à jour les avis et notifications (Secondaire - peut échouer)
            try {
              final String technicianId = jobData['acceptedBy'];
              await FirebaseFirestore.instance.collection('reviews').add({
                'technicianId': technicianId,
                'clientId': currentUser!.uid,
                'rating': rating,
                'comment': comment,
                'jobId': jobId,
                'createdAt': FieldValue.serverTimestamp(),
              });

              final reviewsSnapshot = await FirebaseFirestore.instance
                  .collection('reviews')
                  .where('technicianId', isEqualTo: technicianId)
                  .get();

              double totalRating = 0;
              for (var doc in reviewsSnapshot.docs) {
                totalRating += doc['rating'];
              }
              final average = reviewsSnapshot.size > 0
                  ? totalRating / reviewsSnapshot.size
                  : 0;

              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(technicianId)
                  .update({
                    'averageRating': average,
                    'reviewCount': reviewsSnapshot.size,
                  });

              // Envoyer une notification au technicien
              await FirebaseFirestore.instance.collection('notifications').add({
                'userId': technicianId,
                'title': 'Travail terminé',
                'body':
                    'Le client a marqué la demande "${jobData['title']}" comme terminée et vous a laissé une note.',
                'read': false,
                'createdAt': FieldValue.serverTimestamp(),
                'type': 'job_completed',
                'jobId': jobId,
              });
            } catch (e) {
              debugPrint(
                '⚠️ Erreur lors de la mise à jour des avis/notifications : $e',
              );
            }
          } catch (e) {
            debugPrint('❌ Erreur completion : $e');
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Erreur : $e'),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        },
      ),
    );
  }

  void _openChat(String clientId, String clientName) {
    final String effectiveName = clientName.isEmpty ? 'Client' : clientName;
    final chatId = _generateChatId(currentUser!.uid, clientId);

    Navigator.pushNamed(
      context,
      '/chat_conversation',
      arguments: {
        'chatId': chatId,
        'otherName': effectiveName,
        'otherUserId': clientId,
      },
    );
  }

  Future<void> _openChatWithTechnician(
    String technicianId,
    String technicianName,
  ) async {
    final String effectiveTechName = technicianName.isEmpty
        ? 'Technicien'
        : technicianName;
    final chatId = _generateChatId(currentUser!.uid, technicianId);

    final chatDoc = await FirebaseFirestore.instance
        .collection('chats')
        .doc(chatId)
        .get();

    if (!chatDoc.exists) {
      final clientDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .get();

      String clientName = 'Client';
      if (clientDoc.exists) {
        final data = clientDoc.data();
        final String? name = data?['name'];
        if (name != null && name.isNotEmpty) {
          clientName = name;
        } else {
          clientName = currentUser!.email?.split('@')[0] ?? 'Client';
        }
      }

      await FirebaseFirestore.instance.collection('chats').doc(chatId).set({
        'participants': [currentUser!.uid, technicianId],
        'participantNames': {
          currentUser!.uid: clientName,
          technicianId: effectiveTechName,
        },
        'lastMessage': '',
        'lastMessageTime': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    if (mounted) {
      Navigator.pushNamed(
        context,
        '/chat_conversation',
        arguments: {
          'chatId': chatId,
          'otherName': effectiveTechName,
          'otherUserId': technicianId,
        },
      );
    }
  }

  Future<void> _markAsPaid(String jobId) async {
    bool confirm =
        await showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text("Confirmer le paiement"),
            content: const Text(
              "Confirmez-vous que le client a réglé la prestation ?\nCela terminera la demande.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text("Annuler"),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                onPressed: () => Navigator.pop(context, true),
                child: const Text(
                  "Oui, Payé",
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ) ??
        false;

    if (confirm) {
      try {
        await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
          'paymentStatus': 'paid',
          'status': 'terminée',
          'finishedAt': FieldValue.serverTimestamp(),
          'completedBy': currentUser!.uid,
          'completedByName': technicianName,
        });

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('✅ Paiement enregistré et demande terminée'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        debugPrint('Erreur: $e');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _showNonPaidDialog(BuildContext context, String jobId) {
    final TextEditingController remarkController = TextEditingController();

    return showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Signalement Non Payé"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Veuillez indiquer la raison du non-paiement :",
              style: TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: remarkController,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: "Ex: Client absent, refus de payer, reporté...",
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(12),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              if (remarkController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("La remarque est obligatoire")),
                );
                return;
              }

              try {
                await FirebaseFirestore.instance
                    .collection('jobs')
                    .doc(jobId)
                    .update({
                      'paymentStatus': 'unpaid',
                      'paymentRemark': remarkController.text.trim(),
                      'status': 'terminée',
                      'finishedAt': FieldValue.serverTimestamp(),
                      'completedBy': currentUser!.uid,
                      'completedByName': technicianName,
                    });

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('❗ Signalement enregistré'),
                      backgroundColor: Colors.orange,
                    ),
                  );
                }
              } catch (e) {
                debugPrint('Erreur: $e');
              }
            },
            child: const Text(
              "Enregistrer",
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  // Ajout d'une fonction pour déterminer le type de fichier (MIME type)
  String? _getMimeType(String fileName) {
    final extension = fileName.split('.').last.toLowerCase();
    switch (extension) {
      case 'pdf':
        return 'application/pdf';
      case 'xls':
        return 'application/vnd.ms-excel';
      case 'xlsx':
        return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
      case 'doc':
        return 'application/msword';
      case 'docx':
        return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'png':
        return 'image/png';
      default:
        return null; // Laisse le système d'exploitation deviner
    }
  }

  String? _getExtensionFromMimeType(String mimeType) {
    const mimeToExt = {
      'application/pdf': 'pdf',
      'application/vnd.ms-excel': 'xls',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet':
          'xlsx',
      'application/msword': 'doc',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document':
          'docx',
      'image/jpeg': 'jpg',
      'image/png': 'png',
    };
    return mimeToExt[mimeType];
  }

  Future<void> _openUrl(String urlString) async {
    final Uri url = Uri.parse(urlString);
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Impossible d\'ouvrir le lien : $urlString')),
        );
      }
    }
  }

  Future<void> _openBase64File(String base64String, String fileName) async {
    try {
      String cleanBase64 = base64String;
      String? mimeType;
      String finalFileName = fileName;

      // 1. Extraire le type MIME et nettoyer la chaîne Base64 si elle contient un en-tête
      if (base64String.startsWith('data:')) {
        final parts = base64String.split(',');
        if (parts.length > 1) {
          final header = parts.first; // ex: "data:application/pdf;base64"
          final mimePart = header
              .split(';')
              .first; // ex: "data:application/pdf"
          if (mimePart.contains('/')) {
            mimeType = mimePart.split(':').last; // ex: "application/pdf"
          }
          cleanBase64 = parts.last;
        }
      }

      // 2. Si on a un type MIME, on s'assure que l'extension du fichier est correcte
      if (mimeType != null) {
        final extension = _getExtensionFromMimeType(mimeType);
        if (extension != null &&
            !finalFileName.toLowerCase().endsWith('.$extension')) {
          final nameWithoutExt = finalFileName.contains('.')
              ? finalFileName.substring(0, finalFileName.lastIndexOf('.'))
              : finalFileName;
          finalFileName = '$nameWithoutExt.$extension';
        }
      }

      // 3. Nettoyer la chaîne Base64 (espaces, sauts de ligne)
      cleanBase64 = cleanBase64.replaceAll(RegExp(r'\s+'), '');

      // 4. Ajouter le padding manquant si nécessaire
      int missingPadding = cleanBase64.length % 4;
      if (missingPadding != 0) {
        cleanBase64 += '=' * (4 - missingPadding);
      }

      final bytes = base64Decode(cleanBase64);
      final dir = await getTemporaryDirectory();
      final file = File(
        '${dir.path}/$finalFileName',
      ); // Utilise le nom de fichier corrigé

      await file.writeAsBytes(bytes);
      // 5. Ouvrir le fichier en laissant l'OS choisir l'application
      final result = await OpenFile.open(file.path);

      if (result.type != ResultType.done) {
        debugPrint('OpenFile error: ${result.message}');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Impossible d\'ouvrir le fichier: ${result.message}',
              ),
            ),
          );
        }
      }
    } catch (e) {
      debugPrint('Erreur ouverture fichier Base64: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Erreur de décodage du fichier. Il est peut-être corrompu.',
            ),
          ),
        );
      }
    }
  }

  Future<void> _proposeNewQuote(
    String jobId,
    double? currentPrice,
    String? currentDesc,
  ) async {
    final TextEditingController priceController = TextEditingController(
      text: currentPrice != null ? currentPrice.toStringAsFixed(0) : '',
    );
    final TextEditingController descController = TextEditingController(
      text: currentDesc ?? '',
    );

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          currentPrice == null ? "Faire une offre" : "Modifier l'offre",
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Proposez votre tarif et ajoutez une description si nécessaire.",
                style: TextStyle(fontSize: 14, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Prix (DZD)",
                  border: OutlineInputBorder(),
                  suffixText: "DZD",
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: "Description / Note",
                  hintText: "Ex: Déplacement inclus...",
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Annuler"),
          ),
          ElevatedButton(
            onPressed: () {
              final price = double.tryParse(priceController.text.trim());
              if (price == null) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text("Prix invalide")));
                return;
              }
              Navigator.pop(context, {
                'price': price,
                'description': descController.text.trim(),
              });
            },
            child: const Text("Envoyer"),
          ),
        ],
      ),
    );

    if (result != null) {
      try {
        await FirebaseFirestore.instance.collection('jobs').doc(jobId).update({
          'proposalPrice': result['price'],
          'proposalDescription': result['description'],
          'proposalUpdatedAt': FieldValue.serverTimestamp(),
          'quoteProposerId': currentUser!.uid,
          'quoteProposerName': technicianName,
          'status': 'pending_proposal_approval',
          'technicianQuoteUrl': FieldValue.delete(),
        });

        final jobDoc = await FirebaseFirestore.instance
            .collection('jobs')
            .doc(jobId)
            .get();
        final clientId = jobDoc.data()?['clientId'];
        if (clientId != null) {
          await FirebaseFirestore.instance.collection('notifications').add({
            'userId': clientId,
            'title': 'Nouveau devis proposé',
            'body':
                'Le technicien $technicianName propose ${result['price']} DZD.',
            'read': false,
            'createdAt': FieldValue.serverTimestamp(),
            'type': 'quote_proposal',
            'jobId': jobId,
          });
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Offre envoyée au client !"),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Erreur: $e"), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _acceptProposal(String jobId) async {
    try {
      final jobRef = FirebaseFirestore.instance.collection('jobs').doc(jobId);
      final doc = await jobRef.get();
      if (!doc.exists || !doc.data()!.containsKey('quoteProposerId')) return;

      final data = doc.data()!;
      final proposerId = data['quoteProposerId'];
      final proposerName = data['quoteProposerName'];
      final proposalPrice = data['proposalPrice'];

      await jobRef.update({
        'status': 'en_cours',
        'acceptedBy': proposerId,
        'acceptedByName': proposerName,
        'acceptedAt': FieldValue.serverTimestamp(),
        'agreedPrice': proposalPrice,
      });

      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': proposerId,
        'title': 'Proposition acceptée !',
        'body':
            'Le client a accepté votre devis. La demande est maintenant dans vos "Acceptées".',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'proposal_accepted',
        'jobId': jobId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Proposition acceptée ! Le technicien a été notifié.",
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      debugPrint('Erreur acceptation proposition: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _rejectProposal(String jobId) async {
    try {
      final jobRef = FirebaseFirestore.instance.collection('jobs').doc(jobId);
      final doc = await jobRef.get();
      if (!doc.exists || !doc.data()!.containsKey('quoteProposerId')) return;

      final proposerId = doc.data()!['quoteProposerId'];

      // Remettre le statut à 'ouverte' et supprimer les champs de la proposition
      await jobRef.update({
        'status': 'ouverte',
        'proposalPrice': FieldValue.delete(),
        'proposalDescription': FieldValue.delete(),
        'proposalUpdatedAt': FieldValue.delete(),
        'quoteProposerId': FieldValue.delete(),
        'quoteProposerName': FieldValue.delete(),
      });

      // Notifier le technicien que sa proposition a été refusée
      await FirebaseFirestore.instance.collection('notifications').add({
        'userId': proposerId,
        'title': 'Proposition refusée',
        'body':
            'Le client a refusé votre proposition de devis. La demande est de nouveau disponible.',
        'read': false,
        'createdAt': FieldValue.serverTimestamp(),
        'type': 'proposal_rejected',
        'jobId': jobId,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              "Proposition refusée. La demande est de nouveau visible par tous les techniciens.",
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      debugPrint('Erreur refus proposition: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Widget _buildJobCard(Map<String, dynamic> jobData, String jobId) {
    final String title = jobData['title'] ?? 'Sans titre';
    final String category = jobData['category'] ?? 'Non spécifiée';
    final String description = jobData['description'] ?? '';
    final String status = jobData['status'] ?? 'ouverte';
    final String clientName = jobData['clientName'] ?? 'Client';
    final String clientId = jobData['clientId'] ?? '';
    final List<String> photos = List<String>.from(jobData['photos'] ?? []);
    final Timestamp? createdAt = jobData['createdAt'];
    final String date = createdAt != null
        ? '${createdAt.toDate().day.toString().padLeft(2, '0')}/${createdAt.toDate().month.toString().padLeft(2, '0')}/${createdAt.toDate().year}'
        : 'Date inconnue';

    final double? latitude = jobData['latitude'];
    final double? longitude = jobData['longitude'];
    final double? distance = _calculateDistance(latitude, longitude);

    final bool isAcceptedByMe =
        _isTechnicianMode &&
        status == 'en_cours' &&
        jobData['acceptedBy'] == currentUser!.uid;
    final bool isMyJobAccepted =
        !_isTechnicianMode &&
        status == 'en_cours' &&
        jobData['acceptedBy'] != null;

    final String? technicianId = jobData['acceptedBy'];
    final String? technicianName = jobData['acceptedByName'];

    final String? adminQuoteUrl = jobData['adminQuoteUrl'];
    final String? adminQuoteBase64 = jobData['adminQuoteBase64'];
    final String? adminQuoteFilename = jobData['adminQuoteFilename'];
    final String? technicianQuoteUrl = jobData['technicianQuoteUrl'];

    final double? proposalPrice = (jobData['proposalPrice'] as num?)
        ?.toDouble();
    final String? proposalDescription =
        jobData['proposalDescription'] as String?;

    final bool hasQuote =
        technicianQuoteUrl != null ||
        adminQuoteUrl != null ||
        adminQuoteBase64 != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: _getStatusColor(status),
                  child: Text(
                    category.isNotEmpty ? category[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _isTechnicianMode
                                  ? '$category • $clientName'
                                  : '$category • ${technicianName ?? "En attente"}',
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ),
                          if (isAcceptedByMe) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _openChat(clientId, clientName),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF1976D2,
                                  ).withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.chat_bubble,
                                  color: Color(0xFF1976D2),
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                          if (isMyJobAccepted &&
                              technicianId != null &&
                              technicianName != null) ...[
                            const SizedBox(width: 8),
                            InkWell(
                              onTap: () => _openChatWithTechnician(
                                technicianId,
                                technicianName,
                              ),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF1976D2,
                                  ).withOpacity(0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.chat_bubble,
                                  color: Color(0xFF1976D2),
                                  size: 20,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _getStatusColor(status).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _getStatusText(status),
                    style: TextStyle(
                      color: _getStatusColor(status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Spacer(),
                if (_isTechnicianMode && distance != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.location_on,
                          size: 16,
                          color: Colors.blue.shade700,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '${distance.toStringAsFixed(1)} km',
                          style: TextStyle(
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(date, style: const TextStyle(color: Colors.grey)),
              ],
            ),
            const SizedBox(height: 12),

            if (jobData['adminApprovedPrice'] != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.attach_money,
                      color: Colors.green.shade700,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Prix approuvé: ${jobData['adminApprovedPrice']} DZD',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade700,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (jobData['agreedPrice'] != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Text(
                  'Prix convenu: ${jobData['agreedPrice']} DZD',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.blue.shade900,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],

            if (hasQuote) ...[
              Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    // Logique d'ouverture conservée à l'identique
                    if (technicianQuoteUrl != null) {
                      _openUrl(technicianQuoteUrl!);
                    } else if (adminQuoteBase64 != null) {
                      _openBase64File(
                        adminQuoteBase64!,
                        adminQuoteFilename ?? 'devis.pdf',
                      );
                    } else if (adminQuoteUrl != null) {
                      if (adminQuoteUrl.startsWith('data:')) {
                        _openBase64File(adminQuoteUrl!, 'devis_initial.pdf');
                      } else {
                        _openUrl(adminQuoteUrl!);
                      }
                    }
                  },
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: Colors.white,
                      border: Border.all(color: const Color(0xFF1976D2).withOpacity(0.2), width: 1),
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
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1976D2).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.description_rounded,
                            color: Color(0xFF1976D2),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                technicianQuoteUrl != null ? 'DEVIS DU TECHNICIEN' : 'DEVIS INITIAL',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: Color(0xFF1976D2),
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                technicianQuoteUrl != null ? 'Lien vers le document' : 'Fichier joint (PDF/Excel)',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Colors.grey),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],

            const Text(
              'Description:',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(description, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 12),

            if (photos.isNotEmpty) ...[
              const Text(
                'Photos:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 100,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: photos.length,
                  itemBuilder: (context, index) {
                    return Container(
                      margin: const EdgeInsets.only(right: 8),
                      width: 100,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        // 2. Logique intelligente : URL ou Base64
                        child: Builder(
                          builder: (context) {
                            final photoData = photos[index];
                            if (photoData.startsWith('http')) {
                              return Image.network(
                                photoData,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.error),
                              );
                            }
                            try {
                              // Nettoyage au cas où le préfixe 'data:image/jpeg;base64,' est présent
                              final cleanBase64 = photoData.contains(',')
                                  ? photoData.split(',').last
                                  : photoData;
                              final bytes = base64Decode(cleanBase64);
                              return Image.memory(
                                bytes,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) =>
                                    const Icon(Icons.broken_image),
                              );
                            } catch (e) {
                              return const Icon(
                                Icons.broken_image,
                                color: Colors.red,
                              );
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],

            // NOUVEAU : Bloc de confirmation pour le client
            if (!_isTechnicianMode &&
                status == 'pending_client_confirmation') ...[
              const Divider(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 48,
                      color: Colors.orange,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'ACTION REQUISE',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.orange,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'L\'administrateur a validé votre demande.\nConfirmez le prix pour la publier :',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black87, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${jobData['adminApprovedPrice'] ?? 0} DZD',
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => _confirmJobPrice(jobId, title),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          elevation: 2,
                        ),
                        child: const Text(
                          'ACCEPTER LE PRIX',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // NOUVEAU : Bloc d'approbation de la proposition du technicien
            if (!_isTechnicianMode &&
                status == 'pending_proposal_approval') ...[
              const Divider(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.deepPurple.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.deepPurple.shade100),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.rate_review,
                      size: 48,
                      color: Colors.deepPurple,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'PROPOSITION DE ${jobData['quoteProposerName']?.toUpperCase() ?? 'TECHNICIEN'}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Le technicien a proposé un tarif pour votre demande.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.black87, fontSize: 15),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '${proposalPrice ?? 0} DZD',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.deepPurple,
                      ),
                    ),
                    if (proposalDescription != null &&
                        proposalDescription.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(
                          proposalDescription,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _rejectProposal(jobId),
                            icon: const Icon(Icons.close),
                            label: const Text('Refuser'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _acceptProposal(jobId),
                            icon: const Icon(Icons.check),
                            label: const Text('Accepter'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            if (_isTechnicianMode &&
                (status == 'ouverte' || status == 'refusée')) ...[
              const Divider(height: 32),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _acceptJob(jobId, clientName, clientId),
                      icon: const Icon(Icons.check),
                      label: const Text('Accepter'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _refuseJob(jobId),
                      icon: const Icon(Icons.close, color: Colors.red),
                      label: const Text(
                        'Refuser',
                        style: TextStyle(color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                ],
              ),
              if (status == 'ouverte') ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _proposeNewQuote(
                      jobId,
                      proposalPrice,
                      proposalDescription,
                    ),
                    icon: const Icon(Icons.monetization_on_outlined),
                    label: Text(
                      proposalPrice != null
                          ? 'Modifier mon offre'
                          : 'Faire une offre',
                    ),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.orange.shade800,
                      side: BorderSide(color: Colors.orange.shade300),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],

            if (_isTechnicianMode &&
                status == 'terminée' &&
                jobData['paymentStatus'] == null) ...[
              const Divider(height: 32),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  children: [
                    const Text(
                      "Le client a validé la fin des travaux.\nConfirmez le paiement :",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.deepOrange,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline,
                              size: 20,
                            ),
                            label: const Text("Payé"),
                            onPressed: () => _markAsPaid(jobId),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.shade600,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            icon: const Icon(Icons.cancel_outlined, size: 20),
                            label: const Text("Non Payé"),
                            onPressed: () => _showNonPaidDialog(context, jobId),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            if (isAcceptedByMe) ...[
              const Divider(height: 32),
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openChat(clientId, clientName),
                      icon: const Icon(Icons.chat_bubble),
                      label: Text('Discuter avec $clientName'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1976D2),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  if (proposalPrice != null) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: () => _proposeNewQuote(
                          jobId,
                          proposalPrice,
                          proposalDescription,
                        ),
                        icon: const Icon(Icons.edit),
                        label: const Text('Modifier l\'offre'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.orange.shade800,
                          side: BorderSide(color: Colors.orange.shade300),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],

            if (isMyJobAccepted &&
                technicianId != null &&
                technicianName != null) ...[
              const Divider(height: 32),
              Column(
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _openChatWithTechnician(technicianId, technicianName),
                      icon: const Icon(Icons.chat_bubble),
                      label: Text('Discuter avec $technicianName'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1976D2),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _completeJob(jobId, technicianName, jobData),
                      icon: const Icon(Icons.check_circle),
                      label: const Text('Marquer comme terminé'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildJobsList(
    Stream<QuerySnapshot> stream, {
    bool Function(Map<String, dynamic>, String)? filter,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('Erreur : ${snapshot.error}'));
        }

        var docs = snapshot.data!.docs;

        if (filter != null) {
          docs = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return filter(data, doc.id);
          }).toList();
        }

        if (docs.isEmpty) {
          return const Center(child: Text('Aucune demande pour le moment'));
        }

        List<QueryDocumentSnapshot> sortedDocs = docs.toList();
        if (_isTechnicianMode && _technicianPosition != null) {
          sortedDocs.sort((a, b) {
            final dataA = a.data() as Map<String, dynamic>;
            final dataB = b.data() as Map<String, dynamic>;
            final distanceA = _calculateDistance(
              dataA['latitude'],
              dataA['longitude'],
            );
            final distanceB = _calculateDistance(
              dataB['latitude'],
              dataB['longitude'],
            );
            if (distanceA == null && distanceB == null) return 0;
            if (distanceA == null) return 1;
            if (distanceB == null) return -1;
            return distanceA.compareTo(distanceB);
          });
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: sortedDocs.length,
          itemBuilder: (context, index) {
            final jobData = sortedDocs[index].data() as Map<String, dynamic>;
            final jobId = sortedDocs[index].id;
            return _buildJobCard(jobData, jobId);
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (currentUser == null) {
      return const LoginScreen(); // Affiche l'écran de connexion au lieu du texte
    }

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          _isTechnicianMode ? 'Demandes de Service' : 'Mes Demandes',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF1976D2),
        elevation: 0,
        actions: [
          if (_isTechnicianMode)
            IconButton(
              icon: const Icon(Icons.person_outline),
              tooltip: "Mon Profil",
              onPressed: () => Navigator.pushNamed(context, '/profile'),
            ),
          const SizedBox(width: 8),
        ],
        centerTitle: true,
        bottom: _isTechnicianMode
            ? TabBar(
                controller: _tabController,
                labelColor: const Color(0xFF1976D2),
                unselectedLabelColor: Colors.grey,
                indicatorColor: const Color(0xFF1976D2),
                tabs: const [
                  Tab(text: 'Nouvelles'),
                  Tab(text: 'Acceptées'),
                ],
              )
            : null,
      ),
      body: _isTechnicianMode
          ? TabBarView(
              controller: _tabController,
              children: [
                _buildJobsList(
                  FirebaseFirestore.instance
                      .collection('jobs')
                      .where('status', whereIn: ['ouverte', 'refusée'])
                      .snapshots(),
                ),
                _buildJobsList(
                  FirebaseFirestore.instance
                      .collection('jobs')
                      .where('acceptedBy', isEqualTo: currentUser!.uid)
                      .where('status', whereIn: ['en_cours', 'terminée'])
                      .snapshots(),
                ),
              ],
            )
          : _buildJobsList(
              FirebaseFirestore.instance
                  .collection('jobs')
                  .where('clientId', isEqualTo: currentUser!.uid)
                  .orderBy('createdAt', descending: true) // Tri par date
                  .snapshots(),
            ),
      floatingActionButton: _isTechnicianMode
          ? FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/map_jobs'),
              backgroundColor: const Color(0xFF1976D2),
              child: const Icon(Icons.map, color: Colors.white),
            )
          : FloatingActionButton(
              onPressed: () => Navigator.pushNamed(context, '/post_job'),
              backgroundColor: const Color(0xFF1976D2),
              child: const Icon(Icons.add, color: Colors.white),
            ),
    );
  }
}
