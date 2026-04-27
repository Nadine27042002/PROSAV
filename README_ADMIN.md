# 🎯 Dashboard Admin - TechMarket DZ

## 📋 Instructions de configuration

### 1. Configuration Firebase

Ouvrez le fichier `web/admin_dashboard.html` et remplacez la configuration Firebase (ligne 300) :

```javascript
const firebaseConfig = {
    apiKey: "VOTRE_API_KEY",
    authDomain: "VOTRE_AUTH_DOMAIN",
    projectId: "VOTRE_PROJECT_ID",
    storageBucket: "VOTRE_STORAGE_BUCKET",
    messagingSenderId: "VOTRE_MESSAGING_SENDER_ID",
    appId: "VOTRE_APP_ID"
};
```

Vous pouvez trouver ces informations dans :
- Firebase Console → Paramètres du projet → Vos applications → Configuration SDK

### 2. Créer un compte admin dans Firestore

Vous devez créer manuellement un utilisateur admin dans Firestore :

1. Créez d'abord un compte via l'app Flutter (inscription client)
2. Allez dans Firebase Console → Firestore Database
3. Trouvez le document de cet utilisateur dans la collection `users`
4. Modifiez le champ `type` de `client` à `admin`

### 3. Déploiement

#### Option A : Serveur local (pour tester)
```bash
# Installez un serveur local simple
npm install -g http-server

# Lancez depuis le dossier web/
http-server
```

Puis ouvrez : `http://localhost:8080/admin_dashboard.html`

#### Option B : Firebase Hosting (recommandé)
```bash
# Installez Firebase CLI
npm install -g firebase-tools

# Connectez-vous à Firebase
firebase login

# Initialisez Firebase Hosting
firebase init hosting

# Choisissez :
# - Hosting: Configure files for Firebase Hosting
# - Use an existing project
# - Public directory: web
# - Configure as single-page app: No
# - Set up automatic builds: No

# Déployez
firebase deploy --only hosting
```

Votre dashboard sera accessible sur : `https://votre-projet.web.app/admin_dashboard.html`

## 🔐 Connexion

1. Email : L'email du compte admin que vous avez créé
2. Mot de passe : Le mot de passe de ce compte

## ✨ Fonctionnalités

### 📊 Statistiques en temps réel
- Nombre de demandes en attente de validation
- Nombre de demandes approuvées et ouvertes
- Nombre de demandes en cours
- Nombre de demandes terminées

### 📝 Gestion des demandes
- **Filtrage** : En attente / Approuvées / Rejetées / Toutes
- **Validation** : Approuver ou rejeter les demandes
- **Prix** : Définir le prix approuvé
- **Commentaires** : Ajouter des commentaires
- **Photos** : Voir toutes les photos des demandes (cliquez pour agrandir)
- **Localisation** : Voir les coordonnées GPS de chaque demande

### 🔄 Workflow

1. **Client poste une demande** → Statut : `pending_admin`
2. **Admin valide** → 
   - Approuve avec prix → Statut : `ouverte` (visible par techniciens)
   - Rejette → Statut : `rejected_admin`
3. **Technicien accepte** → Statut : `en_cours`
4. **Travail terminé** → Statut : `terminée`

## 🎨 Personnalisation

Le dashboard est entièrement personnalisable. Vous pouvez modifier :
- Les couleurs dans la section `<style>`
- Les filtres et catégories
- Les statistiques affichées
- L'interface utilisateur

## 🔒 Sécurité

⚠️ **Important** : Assurez-vous de configurer les règles de sécurité Firestore :

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read: if request.auth != null;
      allow write: if request.auth.uid == userId;
    }
    
    match /jobs/{jobId} {
      allow read: if request.auth != null;
      allow create: if request.auth != null;
      allow update: if request.auth != null && (
        request.auth.token.type == 'admin' ||
        resource.data.clientId == request.auth.uid ||
        resource.data.acceptedBy == request.auth.uid
      );
    }
  }
}
```

## 📱 Responsive

Le dashboard est responsive et fonctionne sur :
- 💻 Desktop
- 📱 Tablette  
- 📱 Mobile

## 🆘 Support

Pour toute question ou problème, contactez le support technique.