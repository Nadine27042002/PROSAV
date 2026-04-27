const functions = require('firebase-functions');
const admin = require('firebase-admin');
admin.initializeApp();

/**
 * Déclenché lorsqu'un nouveau message est ajouté dans n'importe quelle conversation.
 */
exports.sendChatNotification = functions.firestore
    .document('chats/{chatId}/messages/{messageId}')
    .onCreate(async (snapshot, context) => {
        const message = snapshot.data();
        const chatId = context.params.chatId;
        const senderId = message.senderId;
        const text = message.text;

        // 1. Récupérer les infos du chat pour trouver le destinataire
        const chatDoc = await admin.firestore().collection('chats').doc(chatId).get();
        if (!chatDoc.exists) return null;

        const chatData = chatDoc.data();
        const participants = chatData.participants;
        
        // Le destinataire est l'autre participant
        const recipientId = participants.find(uid => uid !== senderId);
        if (!recipientId) return null;

        // 2. Récupérer le token FCM du destinataire
        const userDoc = await admin.firestore().collection('users').doc(recipientId).get();
        if (!userDoc.exists) return null;

        const fcmToken = userDoc.data().fcmToken;
        if (!fcmToken) return null; // L'utilisateur n'a pas de token enregistré

        // 3. Récupérer le nom de l'expéditeur
        const senderName = chatData.participantNames[senderId] || "Nouveau message";

        // 4. Construire et envoyer la notification
        const payload = {
            notification: {
                title: senderName,
                body: text.length > 100 ? text.substring(0, 97) + "..." : text,
                clickAction: 'FLUTTER_NOTIFICATION_CLICK',
            },
            data: {
                chatId: chatId,
                senderId: senderId,
                screen: 'chat',
            }
        };

        return admin.messaging().sendToDevice(fcmToken, payload);
    });