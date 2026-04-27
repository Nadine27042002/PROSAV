# 🔧 Résolution des Problèmes Firebase Storage

## ❌ Erreur "No Object Exists"

Cette erreur survient généralement pour l'une de ces raisons :

### 1. **Règles Firebase Storage incorrectes** (Cause la plus fréquente)

#### Solution : Mettre à jour les règles
1. Allez sur [Firebase Console](https://console.firebase.google.com)
2. Sélectionnez votre projet : `testm-b7ab4`
3. Dans le menu latéral : **Storage** → **Rules**
4. Copiez et collez les règles corrigées du fichier `storage.rules`
5. Cliquez sur **Publier**

#### Règles SIMPLIFIÉES (Recommandé pour débloquer) :
⚠️ **Important :** Effacez tout le contenu de l'éditeur avant de coller ceci.

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

---

### 2. **Bucket Storage non créé**

#### Vérification :
1. Allez sur [Firebase Console](https://console.firebase.google.com)
2. **Storage** dans le menu latéral
3. Si vous voyez "Get Started", cliquez dessus pour créer le bucket

#### Création du bucket :
```
Bucket name: testm-b7ab4.firebasestorage.app (automatique)
Location: Choisir la région la plus proche
Mode: Production (pas test mode)
```

---

### 3. **Utilisateur non authentifié**

#### Vérification :
- L'utilisateur doit être connecté via Firebase Auth
- Vérifier que `FirebaseAuth.instance.currentUser` n'est pas null

#### Dans le code :
```dart
if (currentUser == null) {
  throw Exception('Utilisateur non connecté');
}
```

---

### 4. **Permissions Android/iOS manquantes**

#### Android (`AndroidManifest.xml`) :
```xml
<manifest>
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
    <uses-permission android:name="android.permission.CAMERA" />
</manifest>
```

#### iOS (`Info.plist`) :
```xml
<dict>
    <key>NSPhotoLibraryUsageDescription</key>
    <string>Nous avons besoin d'accéder à vos photos</string>
    
    <key>NSCameraUsageDescription</key>
    <string>Nous avons besoin d'accéder à votre caméra</string>
</dict>
```

---

### 5. **Problème de configuration Firebase**

#### Vérifier `google-services.json` :
```json
{
  "project_info": {
    "project_id": "testm-b7ab4",
    "storage_bucket": "testm-b7ab4.firebasestorage.app"
  }
}
```

#### Vérifier que Firebase est initialisé :
```dart
// Dans main.dart
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();  // ← Important
  runApp(const MyApp());
}
```

---

## 🔍 Diagnostic Détaillé

### Logs à vérifier

Avec le code amélioré, vous verrez ces logs dans la console :

#### Upload réussi :
```
🔵 Sélection de la source: ImageSource.gallery
✅ Image sélectionnée: /data/.../image.jpg
🔵 Taille du fichier: 245632 bytes
🔵 Upload vers: profile_images/profile_USER_ID.jpg
📊 Progression upload: 25.0%
📊 Progression upload: 50.0%
📊 Progression upload: 75.0%
📊 Progression upload: 100.0%
✅ Upload terminé
✅ URL obtenue: https://firebasestorage.googleapis.com/...
✅ Firestore mis à jour
```

#### Erreur de permission :
```
🔵 Sélection de la source: ImageSource.gallery
✅ Image sélectionnée: /data/.../image.jpg
🔵 Taille du fichier: 245632 bytes
🔵 Upload vers: profile_images/profile_USER_ID.jpg
❌ Erreur Firebase: unauthorized - Permission denied
```

---

## 🛠️ Étapes de Dépannage

### Étape 1 : Vérifier l'authentification
```dart
print('User UID: ${FirebaseAuth.instance.currentUser?.uid}');
print('User Email: ${FirebaseAuth.instance.currentUser?.email}');
```

### Étape 2 : Vérifier les règles Storage
1. Firebase Console → Storage → Rules
2. Vérifier que les règles correspondent au code
3. Publier les nouvelles règles

### Étape 3 : Tester manuellement dans Firebase Console
1. Allez dans Storage → Files
2. Créez manuellement un dossier `profile_images`
3. Uploadez une image de test
4. Essayez de la télécharger

### Étape 4 : Vérifier les quotas
1. Firebase Console → Storage → Usage
2. Vérifier qu'il reste de l'espace disponible

---

## 🧪 Test de Connexion Firebase

Créez ce code de test :

```dart
Future<void> testFirebaseStorage() async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    print('✅ User connected: ${user?.uid}');

    final ref = FirebaseStorage.instance.ref().child('test/test.txt');
    await ref.putString('Test Firebase Storage');
    print('✅ Upload test réussi');

    final url = await ref.getDownloadURL();
    print('✅ URL: $url');

    await ref.delete();
    print('✅ Suppression test réussie');
  } catch (e) {
    print('❌ Erreur test: $e');
  }
}
```

---

## 📋 Checklist de Vérification

Avant d'uploader une photo, vérifiez :

- [ ] Firebase initialisé dans `main.dart`
- [ ] Utilisateur authentifié
- [ ] Règles Storage publiées
- [ ] Bucket Storage créé
- [ ] Permissions Android/iOS configurées
- [ ] `google-services.json` correct
- [ ] Internet actif
- [ ] Espace de stockage disponible

---

## 🔐 Règles de Sécurité Recommandées

### Pour le développement (temporaire) :
```javascript
// ⚠️ Ne PAS utiliser en production
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### Pour la production :
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /profile_images/profile_{userId}.jpg {
      allow read: if request.auth != null;
      allow write: if request.auth != null
                   && request.auth.uid == userId
                   && request.resource.size < 5 * 1024 * 1024
                   && request.resource.contentType.matches('image/.*');
    }
  }
}
```

---

## 🚨 Erreurs Courantes et Solutions

### Erreur : `permission-denied`
**Cause** : Règles Storage trop restrictives
**Solution** : Mettre à jour les règles dans Firebase Console

### Erreur : `unauthenticated`
**Cause** : Utilisateur non connecté
**Solution** : Vérifier `FirebaseAuth.instance.currentUser`

### Erreur : `quota-exceeded`
**Cause** : Quota de stockage dépassé
**Solution** : Upgrader le plan Firebase ou nettoyer le Storage

### Erreur : `object-not-found`
**Cause** : Fichier n'existe pas ou mauvais chemin
**Solution** : Vérifier le chemin dans le code et les règles

### Erreur : `invalid-checksum`
**Cause** : Fichier corrompu
**Solution** : Réessayer avec une autre image

---

## 💡 Bonnes Pratiques

1. **Toujours logger les étapes** :
   ```dart
   debugPrint('🔵 Étape en cours...');
   ```

2. **Gérer les erreurs spécifiquement** :
   ```dart
   on FirebaseException catch (e) {
     switch (e.code) {
       case 'permission-denied':
         // Message spécifique
         break;
     }
   }
   ```

3. **Limiter la taille des fichiers** :
   ```dart
   maxWidth: 1024,
   maxHeight: 1024,
   imageQuality: 85,
   ```

4. **Utiliser des métadonnées** :
   ```dart
   final metadata = SettableMetadata(
     contentType: 'image/jpeg',
     customMetadata: {'uploadedBy': userId},
   );
   ```

---

## 🎯 Solution Rapide

Si vous êtes pressé, utilisez ces règles temporaires (⚠️ pas pour la production) :

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

Puis testez l'upload. Si ça marche, revenez aux règles sécurisées.