enum MessageStatus { sending, sent, delivered, read, failed }

class ChatMessage {
  final String? id;             // server _id (null while still 'sending')
  final String clientMsgId;     // local optimistic id, matches across reconcile
  final String roomId;
  final String sender;
  final String receiver;
  final String body;
  final DateTime createdAt;
  MessageStatus status;

  ChatMessage({
    required this.id,
    required this.clientMsgId,
    required this.roomId,
    required this.sender,
    required this.receiver,
    required this.body,
    required this.createdAt,
    required this.status,
  });

  factory ChatMessage.fromServer(Map<String, dynamic> j) => ChatMessage(
        id: j['_id']?.toString(),
        clientMsgId: j['clientMsgId']?.toString() ?? j['_id']?.toString() ?? '',
        roomId: j['roomId']?.toString() ?? '',
        sender: j['sender']?.toString() ?? '',
        receiver: j['receiver']?.toString() ?? '',
        body: j['body']?.toString() ?? '',
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
        status: j['read'] == true
            ? MessageStatus.read
            : (j['delivered'] == true ? MessageStatus.delivered : MessageStatus.sent),
      );
}
