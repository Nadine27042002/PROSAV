# 🔥 Guide de Configuration Firestore

## ⚠️ PROBLÈME : Erreur de chargement dans l'application

Si vous voyez une erreur lors du chargement des demandes, suivez ces étapes :

---

## 📋 **Étape 1 : Configurer les Règles Firestore**

### 1.1 Aller sur Firebase Console
1. Ouvrez https://console.firebase.google.com/
2. Sélectionnez votre projet
3. Dans le menu de gauche, cliquez sur **"Firestore Database"**
4. Cliquez sur l'onglet **"Règles"**

### 1.2 Copier les règles
Copiez ce code et collez-le dans l'éditeur de règles :

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && request.auth.uid == userId;
    }
    match /jobs/{jobId} {
      allow read, write: if request.auth != null;
    }
    match /chats/{chatId}/{document=**} {
      allow read, write: if request.auth != null;
    }
    match /notifications/{notificationId} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### 1.3 Publier les règles
Cliquez sur le bouton **"Publier"** en haut à droite.

---

## 📋 **Étape 2 : Configurer les Règles Storage**

### 2.1 Aller sur Storage
1. Dans le menu de gauche, cliquez sur **"Storage"**
2. Cliquez sur l'onglet **"Règles"**

### 2.2 Copier les règles
Copiez ce code et collez-le dans l'éditeur de règles :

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

### 2.3 Publier les règles
Cliquez sur le bouton **"Publier"** en haut à droite.

---

## 📋 **Étape 3 : Vérifier la structure Firestore**

### 3.1 Créer la collection 'jobs' (si elle n'existe pas)
1. Allez dans **Firestore Database** → **Données**
2. Cliquez sur **"Démarrer une collection"**
3. Nom de la collection : `jobs`
4. Ajoutez un document de test avec ces champs :
   - `title` (string) : "Test"
   - `description` (string) : "Test description"
   - `category` (string) : "Plomberie"
   - `status` (string) : "ouverte"
   - `clientId` (string) : "test123"
   - `clientName` (string) : "Test User"
   - `photos` (array) : []
   - `createdAt` (timestamp) : (cliquez sur "Ajouter un champ" → timestamp → maintenant)

### 3.2 Vérifier la collection 'users'
Assurez-vous que la collection `users` existe et contient vos utilisateurs.

---

## 📋 **Étape 4 : Tester l'application**

### 4.1 Redémarrer l'application
```bash
flutter run
```

### 4.2 Se connecter
Connectez-vous avec `nadine@gmail.com`

### 4.3 Publier une demande
1. Cliquez sur le bouton **+** en bas à droite
2. Remplissez le formulaire
3. Cliquez sur **"Publier"**

### 4.4 Vérifier dans Firestore
Allez dans Firebase Console → Firestore → Collection `jobs`
Vous devriez voir votre nouvelle demande !

---

## 🐛 **Messages d'erreur courants**

### Erreur : "PERMISSION_DENIED"
**Cause** : Les règles Firestore sont trop restrictives
**Solution** : Suivez l'Étape 1 pour configurer les règles

### Erreur : "Index manquant"
**Cause** : Firestore a besoin d'un index pour la requête
**Solution** : Cliquez sur le lien dans l'erreur pour créer l'index automatiquement

### Erreur : "Collection introuvable"
**Cause** : La collection `jobs` n'existe pas
**Solution** : Suivez l'Étape 3.1 pour créer la collection

### Erreur : "UNAVAILABLE"
**Cause** : Pas de connexion internet
**Solution** : Vérifiez votre connexion internet

---

## ✅ **Vérification finale**

Après avoir suivi toutes les étapes :

1. ✅ Les règles Firestore sont publiées
2. ✅ Les règles Storage sont publiées
3. ✅ La collection `jobs` existe
4. ✅ Vous pouvez publier une demande
5. ✅ La demande apparaît dans "Mes Demandes"

---

## 📞 **Besoin d'aide ?**

Si vous voyez toujours une erreur :
1. Copiez le message d'erreur EXACT
2. Vérifiez dans la console Flutter (terminal)
3. Vérifiez dans Firebase Console → Firestore → Règles
