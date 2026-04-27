# 🔥 Guide : Créer les Index Firestore

## ⚠️ Problème : "Index manquant"

Si vous voyez cette erreur dans la console :
```
FIRESTORE (9.x.x) INTERNAL ASSERTION FAILED: Unexpected state
The query requires an index. You can create it here: https://console.firebase.google.com/...
```

## ✅ Solution : Créer les Index

### Méthode 1 : Automatique (Recommandé)

1. **Lancez l'application** et essayez d'afficher les demandes
2. **Regardez la console** (dans Android Studio ou VS Code)
3. **Cliquez sur le lien** qui apparaît dans l'erreur
4. **Attendez 2-3 minutes** que l'index se crée
5. **Rechargez l'application**

### Méthode 2 : Manuelle

1. Allez sur [Firebase Console](https://console.firebase.google.com/)
2. Sélectionnez votre projet
3. Allez dans **Firestore Database** → **Index**
4. Cliquez sur **"Créer un index"**
5. Ajoutez ces index :

#### Index 1 : Demandes ouvertes triées par date
- **Collection** : `jobs`
- **Champs** :
  - `status` : Ascending
  - `createdAt` : Descending
- **Statut de la requête** : Collection
- Cliquez sur **"Créer"**

#### Index 2 : Demandes acceptées par technicien
- **Collection** : `jobs`
- **Champs** :
  - `status` : Ascending
  - `acceptedBy` : Ascending
- **Statut de la requête** : Collection
- Cliquez sur **"Créer"**

#### Index 3 : Demandes par client
- **Collection** : `jobs`
- **Champs** :
  - `clientId` : Ascending
- **Statut de la requête** : Collection
- Cliquez sur **"Créer"**

## 🧪 Tester

1. Attendez que les index soient **"Activés"** (2-3 minutes)
2. Relancez l'application
3. Connectez-vous en tant que **technicien**
4. ✅ Vous devriez voir **toutes les demandes ouvertes** triées par date

## 📝 Notes

- Les index sont **nécessaires** pour les requêtes avec plusieurs `where()` ou `orderBy()`
- Firebase crée automatiquement les index simples (1 champ)
- Les index composites (2+ champs) doivent être créés manuellement

