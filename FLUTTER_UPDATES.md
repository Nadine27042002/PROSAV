# 📱 Mises à jour Application Flutter

Voici les codes pour :
1. **Auto-Login** (Se souvenir de moi)
2. **Notifications** (Recevoir les alertes)

## 1. Auto-Login (Se souvenir de moi)

Pour que l'utilisateur ne se connecte qu'une seule fois, modifiez votre fichier `lib/main.dart`.

Remplacez `home: LoginScreen()` par un `StreamBuilder` qui vérifie si l'utilisateur est déjà connecté.

```dart
// Dans lib/main.dart

import 'package:firebase_auth/firebase_auth.dart';
// ... autres imports

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ProSav',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      // ⚠️ REMPLACEZ 'home: LoginScreen()' PAR CECI :
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          // 1. Si on attend la connexion
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }

          // 2. Si l'utilisateur est connecté
          if (snapshot.hasData) {
            // Rediriger directement vers l'accueil
            return const HomeScreen(); // ou BottomNavBar() selon votre code
          }

          // 3. Sinon, afficher l'écran de connexion
          return const LoginScreen();
        },
      ),
    );
  }
}
```

## 2. Notifications dans l'application

Pour afficher les notifications (comme "Demande terminée") dans l'application, ajoutez ce code dans votre `HomeScreen`.

```dart
// Dans lib/home_screen.dart (dans initState)

void _setupNotifications() {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) return;

  FirebaseFirestore.instance
      .collection('notifications')
      .where('userId', isEqualTo: user.uid)
      .where('read', isEqualTo: false)
      .snapshots()
      .listen((snapshot) {
    for (var change in snapshot.docChanges) {
      if (change.type == DocumentChangeType.added) {
        final data = change.doc.data() as Map<String, dynamic>;
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text("${data['title']}: ${data['body']}"),
              backgroundColor: Colors.green,
              duration: Duration(seconds: 5),
            ),
          );
          // Marquer comme lu
          change.doc.reference.update({'read': true});
        }
      }
    }
  });
}
```
