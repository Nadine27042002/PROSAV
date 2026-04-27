# ✏️ Fonctionnalités d'Édition du Profil

## Vue d'ensemble
Les utilisateurs peuvent maintenant modifier toutes leurs informations personnelles directement depuis l'écran de profil.

## ✅ Informations Modifiables

### 1. **Photo de Profil**
#### Comment modifier :
- Cliquer sur la photo de profil (cercle avec icône caméra)
- Choisir entre :
  - 📷 Appareil photo (prendre une nouvelle photo)
  - 🖼️ Galerie (sélectionner une photo existante)

#### Processus :
```dart
1. Sélection de l'image (compression automatique 1024x1024, 85%)
2. Upload vers Firebase Storage
3. Récupération de l'URL de téléchargement
4. Mise à jour du champ 'photoUrl' dans Firestore
5. Affichage immédiat de la nouvelle photo (StreamBuilder)
```

#### Stockage :
- **Firebase Storage** : `profile_images/profile_{userId}.jpg`
- **Firestore** : Champ `photoUrl` dans le document utilisateur

---

### 2. **Email**
#### Comment modifier :
- Cliquer sur l'icône ✏️ à côté de l'email
- Dialogue de modification s'ouvre

#### Processus sécurisé :
```dart
1. Saisir le nouvel email
2. Confirmer avec le mot de passe actuel (ré-authentification)
3. Mise à jour dans Firebase Auth
4. Email de vérification envoyé automatiquement
5. Mise à jour dans Firestore
```

#### Sécurité :
- ✅ Ré-authentification obligatoire
- ✅ Validation du format email
- ✅ Vérification avant mise à jour (verifyBeforeUpdateEmail)
- ✅ Gestion des erreurs Firebase Auth

#### Messages d'erreur :
- ❌ Mot de passe incorrect
- ❌ Email déjà utilisé
- ❌ Email invalide
- ❌ Reconnexion requise

---

### 3. **Téléphone**
#### Comment modifier :
- Cliquer sur l'icône ✏️ à côté du téléphone
- Dialogue de modification s'ouvre

#### Processus :
```dart
1. Saisir le nouveau numéro
2. Validation (non vide)
3. Mise à jour dans Firestore
4. Confirmation avec SnackBar
```

#### Stockage :
- **Firestore** : Champ `phone` dans le document utilisateur

---

### 4. **Mot de Passe**
#### Comment modifier :
- Bouton "Changer le mot de passe" en bas du profil
- Dialogue de modification s'ouvre

#### Processus sécurisé :
```dart
1. Saisir le mot de passe actuel
2. Saisir le nouveau mot de passe
3. Confirmer le nouveau mot de passe
4. Ré-authentification
5. Mise à jour du mot de passe dans Firebase Auth
```

#### Validation :
- ✅ Minimum 6 caractères
- ✅ Confirmation identique
- ✅ Mot de passe actuel correct

---

### 5. **Photos Supplémentaires** (Techniciens uniquement)
#### Comment modifier :
- Bouton ➕ dans la section "Mes photos"
- Choisir entre :
  - 📷 Prendre une photo
  - 🖼️ Sélectionner plusieurs photos

#### Processus :
```dart
1. Sélection des photos
2. Upload vers FreeImage.host API
3. Récupération des URLs
4. Ajout au tableau 'additionalPhotos' dans Firestore
5. Affichage immédiat dans la liste
```

#### Suppression :
- Cliquer sur le ❌ sur chaque photo
- Confirmation requise
- Suppression du tableau Firestore

#### Stockage :
- **FreeImage.host** : Service gratuit pour les images
- **Firestore** : Tableau `additionalPhotos` dans le document utilisateur

---

### 6. **Localisation** (Techniciens uniquement)
#### Comment modifier :
- Cliquer sur "Actualiser ma position"
- OU icône ✏️ dans la section "Ma localisation"

#### Processus :
```dart
1. Demander la permission de localisation
2. Obtenir la position GPS actuelle
3. Géocodage inverse (coordonnées → adresse)
4. Mise à jour dans Firestore
5. Affichage de la nouvelle adresse
```

#### Données sauvegardées :
```javascript
{
  latitude: 36.7525,
  longitude: 3.0420,
  address: "Rue Didouche Mourad, Alger, Algérie",
  locationUpdatedAt: Timestamp
}
```

---

### 7. **Disponibilité** (Techniciens uniquement)
#### Comment modifier :
- Toggle switch dans la carte "Disponible pour de nouvelles demandes"

#### Processus :
```dart
1. Cliquer sur le switch
2. Mise à jour immédiate dans Firestore
3. Feedback visuel (SnackBar)
```

#### Utilité :
- Permet aux techniciens d'indiquer s'ils acceptent de nouvelles demandes
- Visible par les clients lors de la recherche

---

## 🎨 Interface Utilisateur

### Cartes d'Information avec Édition
```
┌─────────────────────────────────────┐
│ 📧  Email                      [✏️]  │
│     user@example.com                │
└─────────────────────────────────────┘

┌─────────────────────────────────────┐
│ 📱  Téléphone                  [✏️]  │
│     +213 XXX XXX XXX                │
└─────────────────────────────────────┘
```

### Dialogues de Modification

#### Email
```
┌─────────────────────────────────────┐
│ 📧 Modifier l'email                 │
│                                     │
│ Pour des raisons de sécurité...     │
│                                     │
│ [Nouvel email               ]       │
│ [Mot de passe actuel        ]       │
│                                     │
│         [Annuler]  [Enregistrer]    │
└─────────────────────────────────────┘
```

#### Téléphone
```
┌─────────────────────────────────────┐
│ 📱 Modifier le téléphone            │
│                                     │
│ [+213 XXX XXX XXX           ]       │
│                                     │
│         [Annuler]  [Enregistrer]    │
└─────────────────────────────────────┘
```

#### Mot de Passe
```
┌─────────────────────────────────────┐
│ 🔒 Changer le mot de passe          │
│                                     │
│ [Mot de passe actuel        ]       │
│ [Nouveau mot de passe       ]       │
│ [Confirmer le mot de passe  ]       │
│                                     │
│         [Annuler]  [Changer]        │
└─────────────────────────────────────┘
```

---

## 📊 Structure Firestore Mise à Jour

```javascript
{
  // Informations modifiables
  email: "user@example.com",           // Éditable ✏️
  phone: "+213 XXX XXX XXX",           // Éditable ✏️
  photoUrl: "https://...",             // Éditable 📷
  
  // Pour techniciens
  additionalPhotos: [...],             // Éditable ➕❌
  latitude: 36.7525,                   // Éditable 📍
  longitude: 3.0420,                   // Éditable 📍
  address: "...",                      // Éditable 📍
  available: true,                     // Éditable 🔄
  
  // Métadonnées
  updatedAt: Timestamp,                // Auto
  locationUpdatedAt: Timestamp,        // Auto
  
  // Non modifiables depuis le profil
  type: "client" | "prestataire",
  isEntreprise: false,
  expertises: [...],
  rc: "...",
  createdAt: Timestamp
}
```

---

## 🔒 Sécurité

### Ré-authentification Requise
Les opérations sensibles nécessitent une ré-authentification :
- ✅ Changement d'email
- ✅ Changement de mot de passe

### Validation des Données
- **Email** : Format valide (@)
- **Téléphone** : Non vide
- **Mot de passe** : Minimum 6 caractères
- **Photos** : Format image valide

### Permissions
- **Localisation** : Permission système requise
- **Caméra** : Permission système requise
- **Galerie** : Permission système requise

---

## 🧪 Tests à Effectuer

### Test Email
- [ ] Modifier avec un email valide
- [ ] Modifier avec un email invalide
- [ ] Modifier avec un email déjà utilisé
- [ ] Modifier avec un mauvais mot de passe
- [ ] Vérifier la réception du mail de vérification

### Test Téléphone
- [ ] Modifier avec un numéro valide
- [ ] Tenter de mettre vide
- [ ] Vérifier l'affichage immédiat

### Test Photo de Profil
- [ ] Upload depuis galerie
- [ ] Prise de photo caméra
- [ ] Vérifier la compression
- [ ] Vérifier l'affichage immédiat

### Test Photos Supplémentaires
- [ ] Upload multiple
- [ ] Prise de photo unique
- [ ] Suppression d'une photo
- [ ] Annulation de suppression

### Test Localisation
- [ ] Obtenir position initiale
- [ ] Actualiser position
- [ ] Permission refusée
- [ ] Service désactivé

### Test Disponibilité
- [ ] Toggle ON → OFF
- [ ] Toggle OFF → ON
- [ ] Vérifier le feedback

### Test Mot de Passe
- [ ] Changement avec mot de passe correct
- [ ] Changement avec mot de passe incorrect
- [ ] Mots de passe non identiques
- [ ] Mot de passe trop court

---

## 📱 Workflow Complet

### Scénario 1 : Client met à jour ses infos
```
1. Client ouvre son profil
2. Clique sur ✏️ à côté de l'email
3. Saisit nouvel email + mot de passe
4. Confirme
5. Reçoit email de vérification
6. Email mis à jour dans Firestore
```

### Scénario 2 : Technicien met à jour son profil
```
1. Technicien ouvre son profil
2. Clique sur sa photo → change la photo
3. Clique sur ➕ → ajoute 3 photos de travaux
4. Clique sur "Actualiser ma position"
5. Toggle disponibilité → OFF (en vacances)
6. Toutes les modifications sont sauvegardées
```

---

## 🎯 Code Principal

### Widget de Carte avec Édition
```dart
Widget _buildInfoCard({
  required IconData icon,
  required String label,
  required String value,
  VoidCallback? onEdit,  // ← Nouveau paramètre
}) {
  return Card(
    child: Row(
      children: [
        Icon(icon),
        Expanded(child: Text(value)),
        if (onEdit != null)  // ← Bouton d'édition
          IconButton(
            icon: Icon(Icons.edit),
            onPressed: onEdit,
          ),
      ],
    ),
  );
}
```

### Modification Email avec Ré-auth
```dart
// Ré-authentification
final credential = EmailAuthProvider.credential(
  email: currentUser!.email!,
  password: password,
);
await currentUser!.reauthenticateWithCredential(credential);

// Mise à jour email
await currentUser!.verifyBeforeUpdateEmail(newEmail);

// Mise à jour Firestore
await FirebaseFirestore.instance
    .collection('users')
    .doc(currentUser!.uid)
    .update({'email': newEmail});
```

---

## 🎉 Résultat Final

Après ces modifications :
- ✅ Email modifiable avec sécurité renforcée
- ✅ Téléphone modifiable facilement
- ✅ Photo de profil modifiable (galerie/caméra)
- ✅ Photos supplémentaires modifiables (techniciens)
- ✅ Localisation modifiable (techniciens)
- ✅ Disponibilité modifiable (techniciens)
- ✅ Mot de passe modifiable
- ✅ Interface intuitive avec boutons ✏️
- ✅ Feedback utilisateur approprié
- ✅ Gestion complète des erreurs
- ✅ Validation des données

---

## 🔗 Fichiers Modifiés

1. `lib/profile_screen.dart`
   - Ajout de `onEdit` dans `_buildInfoCard()`
   - Fonction `_showEditEmailDialog()`
   - Amélioration de `_showEditPhoneDialog()`
   - Boutons d'édition sur email et téléphone
   - Suppression du bouton edit global dans l'AppBar