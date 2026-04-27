# 📍 Fonctionnalité de Localisation des Techniciens

## Vue d'ensemble
Cette fonctionnalité permet aux techniciens/prestataires d'enregistrer et de mettre à jour leur localisation géographique pour faciliter la mise en relation avec les clients.

## ✅ Fonctionnalités Implémentées

### 1. **Lors de l'Inscription** (`signup_prestataire_screen.dart`)

#### Capture de la localisation
- Bouton pour obtenir la position GPS actuelle
- Affichage de l'adresse complète
- Géocodage inverse (coordonnées → adresse)
- Indicateur de chargement pendant l'obtention
- Gestion des permissions et des erreurs

#### Données stockées à l'inscription :
```dart
{
  'latitude': 36.7525,
  'longitude': 3.0420,
  'address': 'Rue Didouche Mourad, Alger, Algérie',
  'locationUpdatedAt': Timestamp,
  // ... autres données utilisateur
}
```

### 2. **Dans le Profil** (`profile_screen.dart`)

#### Affichage de la localisation
- Section dédiée "Ma localisation"
- Carte d'information avec :
  - Icône de localisation
  - Adresse complète
  - Coordonnées GPS précises
  - Date de dernière mise à jour

#### Mise à jour de la localisation
- Bouton "Actualiser ma position"
- Bouton "Définir ma position" (si pas encore définie)
- Icône d'édition dans l'en-tête de section
- Feedback immédiat après mise à jour

### 3. **Utilisation dans MyJobsScreen**

La localisation est déjà utilisée pour :
- Calculer la distance entre le technicien et la demande
- Afficher cette distance sur chaque carte de demande
- Trier les demandes par proximité (potentiel)

## 📊 Structure des Données Firestore

### Document utilisateur technicien
```javascript
{
  // Informations de base
  type: "prestataire",
  isEntreprise: false,
  email: "technicien@example.com",
  phone: "+213 XXX XXX XXX",
  expertises: ["Électricité", "Plomberie"],
  available: true,
  
  // LOCALISATION
  latitude: 36.7525,         // Double
  longitude: 3.0420,         // Double
  address: "Rue Didouche Mourad, Alger, Wilaya d'Alger, Algérie",
  locationUpdatedAt: Timestamp,
  
  // Autres champs
  photoUrl: "...",
  additionalPhotos: [],
  createdAt: Timestamp
}
```

## 🔧 Fonctions Principales

### Obtention de la localisation
```dart
Future<void> _getCurrentLocation() async {
  // 1. Vérifier si le service est activé
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
  
  // 2. Vérifier/Demander les permissions
  LocationPermission permission = await Geolocator.checkPermission();
  
  // 3. Obtenir la position GPS
  Position position = await Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
    ),
  );
  
  // 4. Géocodage inverse (coordonnées → adresse)
  List<Placemark> placemarks = await placemarkFromCoordinates(
    position.latitude,
    position.longitude,
  );
  
  // 5. Sauvegarder dans Firestore
  await FirebaseFirestore.instance
      .collection('users')
      .doc(userId)
      .update({
    'latitude': position.latitude,
    'longitude': position.longitude,
    'address': formattedAddress,
    'locationUpdatedAt': FieldValue.serverTimestamp(),
  });
}
```

### Calcul de distance (déjà implémenté dans my_jobs_screen.dart)
```dart
double? _calculateDistance(double? lat1, double? lon1) {
  if (lat1 == null || lon1 == null || _technicianPosition == null) {
    return null;
  }

  return Geolocator.distanceBetween(
        _technicianPosition!.latitude,
        _technicianPosition!.longitude,
        lat1,
        lon1,
      ) / 1000; // Convertir en km
}
```

## 📱 Interface Utilisateur

### Écran d'inscription
```
┌─────────────────────────────────────┐
│  Localisation / الموقع               │
│  ┌───────────────────────────────┐  │
│  │ 📍 Rue Didouche Mourad...     │  │
│  │                               │  │
│  │ [📍 Obtenir ma position]      │  │
│  └───────────────────────────────┘  │
└─────────────────────────────────────┘
```

### Écran de profil
```
┌─────────────────────────────────────┐
│ Ma localisation            [✏️ Edit] │
│  ┌───────────────────────────────┐  │
│  │ 📍 Rue Didouche Mourad,       │  │
│  │    Alger, Algérie             │  │
│  │    GPS: 36.752500, 3.042000   │  │
│  │                               │  │
│  │ [📍 Actualiser ma position]   │  │
│  └───────────────────────────────┘  │
└─────────────────────────────────────┘
```

### Carte de demande (MyJobsScreen)
```
┌─────────────────────────────────────┐
│ Demande: Installation électrique   │
│ 📍 2.5 km    📅 25/12/2024         │
│                                     │
│ Description: ...                    │
└─────────────────────────────────────┘
```

## ⚙️ Configuration Requise

### Permissions Android (`AndroidManifest.xml`)
```xml
<manifest>
    <!-- Permissions de localisation -->
    <uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    
    <application>
        <!-- ... -->
    </application>
</manifest>
```

### Permissions iOS (`Info.plist`)
```xml
<dict>
    <!-- Localisation -->
    <key>NSLocationWhenInUseUsageDescription</key>
    <string>Nous avons besoin de votre localisation pour afficher les demandes à proximité</string>
    
    <key>NSLocationAlwaysUsageDescription</key>
    <string>Autoriser l'accès à votre localisation pour trouver des clients près de vous</string>
</dict>
```

### Packages requis (déjà installés)
```yaml
dependencies:
  geolocator: ^14.0.2      # Pour obtenir la position GPS
  geocoding: ^4.0.0        # Pour le géocodage inverse
```

## 🎯 Cas d'Utilisation

### 1. Technicien s'inscrit
1. Remplit le formulaire
2. Clique sur "Obtenir ma position"
3. Autorise l'accès à la localisation
4. L'adresse s'affiche automatiquement
5. S'inscrit avec la localisation enregistrée

### 2. Technicien met à jour sa position
1. Va dans son profil
2. Section "Ma localisation"
3. Clique sur "Actualiser ma position"
4. La nouvelle adresse est sauvegardée
5. Les distances sur les demandes sont recalculées

### 3. Client voit la distance
1. Poste une demande avec sa localisation
2. Les techniciens voient la demande
3. Chaque technicien voit la distance calculée
4. Peut décider d'accepter selon la proximité

## 🔍 Gestion des Erreurs

### Service de localisation désactivé
```dart
ScaffoldMessenger.showSnackBar(
  SnackBar(
    content: Text('📍 Veuillez activer la localisation'),
    backgroundColor: Colors.orange,
  ),
);
```

### Permission refusée
```dart
ScaffoldMessenger.showSnackBar(
  SnackBar(
    content: Text('❌ Permission de localisation refusée'),
    backgroundColor: Colors.red,
  ),
);
```

### Permission refusée définitivement
```dart
ScaffoldMessenger.showSnackBar(
  SnackBar(
    content: Text(
      '❌ Permission refusée définitivement.\n'
      'Activez-la dans les paramètres.',
    ),
    backgroundColor: Colors.red,
    duration: Duration(seconds: 4),
  ),
);
```

### Erreur de géocodage
```dart
// Fallback sur les coordonnées GPS
address = 'Lat: 36.752500, Long: 3.042000'
```

## 🧪 Tests à Effectuer

### Tests d'inscription
- [ ] Inscription sans localisation
- [ ] Inscription avec localisation
- [ ] Permission acceptée
- [ ] Permission refusée
- [ ] Service de localisation désactivé

### Tests de profil
- [ ] Affichage adresse existante
- [ ] Affichage "Non définie"
- [ ] Mise à jour de localisation
- [ ] Indicateur de chargement
- [ ] Messages d'erreur

### Tests de distance
- [ ] Calcul correct de la distance
- [ ] Affichage en km
- [ ] Tri par distance (si implémenté)

## 📈 Améliorations Futures Possibles

1. 🗺️ **Carte interactive**
   - Afficher la position sur une carte Google Maps
   - Permettre de déplacer le marqueur
   - Voir les demandes sur une carte

2. 📍 **Rayon de service**
   - Définir un rayon max de déplacement
   - Filtrer les demandes hors rayon
   - Badge "En dehors de ma zone"

3. 🚗 **Calcul d'itinéraire**
   - Distance par la route (pas à vol d'oiseau)
   - Temps de trajet estimé
   - Bouton "Itinéraire" → Google Maps

4. 📊 **Statistiques**
   - Nombre de demandes dans un rayon de X km
   - Distance moyenne aux demandes acceptées
   - Zone géographique la plus active

5. 🔔 **Notifications géolocalisées**
   - Alerte pour nouvelle demande à proximité
   - Définir un rayon de notification

6. 🏢 **Zones de service multiples**
   - Plusieurs adresses pour les entreprises
   - Points de service différents

## 🎉 Résultat Final

Après ces modifications :
- ✅ Les techniciens peuvent enregistrer leur localisation à l'inscription
- ✅ La localisation peut être mise à jour depuis le profil
- ✅ L'adresse complète est affichée lisiblement
- ✅ Les coordonnées GPS sont sauvegardées
- ✅ Les distances sont calculées sur les demandes
- ✅ Gestion complète des permissions et erreurs
- ✅ Feedback utilisateur approprié

## 🔗 Fichiers Modifiés

1. `lib/signup_prestataire_screen.dart`
   - Ajout du bouton de localisation
   - Fonction `_getCurrentLocation()`
   - Sauvegarde lors de l'inscription

2. `lib/profile_screen.dart`
   - Section "Ma localisation"
   - Fonction `_updateLocation()`
   - Affichage de l'adresse

3. `lib/my_jobs_screen.dart` (déjà fait)
   - Calcul de distance
   - Affichage sur les cartes