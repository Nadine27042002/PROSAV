import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

// Tes différents écrans (adapte les noms si nécessaire)
import 'home_screen.dart';
import 'post_job_screen.dart';
import 'my_jobs_screen.dart';
import 'chat_list_screen.dart';
import 'chat_conversation_screen.dart';
import 'profile_screen.dart';
import 'signup_client_screen.dart';
import 'signup_prestataire_screen.dart';
import 'login_screen.dart';
import 'map_technicians_screen.dart';
import 'map_jobs_screen.dart';

// Plugin notifications locales
final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

// Handler pour les messages en background
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print('Message reçu en background : ${message.messageId}');
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // Initialisation notifications locales
  const AndroidInitializationSettings androidSettings =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: androidSettings,
  );

  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  // Création du canal Android (obligatoire pour les notifs importantes)
  const AndroidNotificationChannel channel = AndroidNotificationChannel(
    'techmarket_channel',
    'TechMarket Notifications',
    description: 'Notifications importantes de Prosav DZ',
    importance: Importance.max,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  // Configuration Firebase Messaging
  FirebaseMessaging messaging = FirebaseMessaging.instance;

  // Demande de permission
  await messaging.requestPermission(alert: true, badge: true, sound: true);

  // Messages en foreground
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    RemoteNotification? notification = message.notification;
    AndroidNotification? android = message.notification?.android;

    if (notification != null && android != null) {
      flutterLocalNotificationsPlugin.show(
        notification.hashCode,
        notification.title,
        notification.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            channel.name,
            channelDescription: channel.description,
            importance: Importance.max,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
        ),
      );
    }
  });

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  runApp(const ProsavApp());
}

class ProsavApp extends StatelessWidget {
  const ProsavApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prosav',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1976D2)),
      ),
      // MODIFICATION: L'application démarre toujours sur l'écran de connexion.
      // La logique de redirection automatique est gérée dans LoginScreen.
      home: const LoginScreen(),
      routes: {
        '/home': (context) => const HomeScreen(),
        '/post_job': (context) => const PostJobScreen(),
        '/my_jobs': (context) => const MyJobsScreen(isTechnician: false),
        '/technician_jobs': (context) => const MyJobsScreen(isTechnician: true),
        '/chat_list': (context) => const ChatListScreen(),
        '/chat_conversation': (context) => const ChatConversationScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/signup_client': (context) => const SignupClientScreen(),
        '/signup_prestataire': (context) => const SignupPrestataireScreen(),
        '/login': (context) => const LoginScreen(),
        '/map_technicians': (context) => const MapTechniciansScreen(),
        '/map_jobs': (context) => const MapJobsScreen(),
        // AJOUT: Route pour l'écran des comptes en attente de validation.
        '/pending': (context) => const PendingScreen(),
      },
    );
  }
}

// ────────────────────────────────────────────────
// Écran pour les techniciens en attente de validation
// ────────────────────────────────────────────────
class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 100,
                  color: Colors.orange.shade700,
                ),
                const SizedBox(height: 32),
                const Text(
                  "Compte en attente de validation",
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(
                  "Votre compte prestataire est en cours d'examen.\nVous recevrez une notification dès validation.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey[700]),
                ),
                const SizedBox(height: 48),
                OutlinedButton.icon(
                  icon: const Icon(Icons.logout),
                  label: const Text("Se déconnecter"),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 16,
                    ),
                  ),
                  onPressed: () {
                    // Déconnexion et retour forcé à l'écran de login
                    FirebaseAuth.instance.signOut();
                    Navigator.of(
                      context,
                    ).pushNamedAndRemoveUntil('/login', (route) => false);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
