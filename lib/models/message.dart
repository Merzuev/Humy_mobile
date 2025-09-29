import 'attachment.dart';

class ChatMessage {
  final String id;
  final String roomId;
  final String authorId;
  final String? authorName;
  final String? avatarUrl;
  final String? replyToId;
  final String text;
  final DateTime createdAt;
  final bool isMine;
  final List<Attachment> attachments;

  ChatMessage({
    required this.id,
    required this.roomId,
    required this.authorId,
    this.authorName,
    this.avatarUrl,
    this.replyToId,
    required this.text,
    required this.createdAt,
    required this.isMine,
    this.attachments = const [],
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json, String myUserId) {
    String pick(Map map, List<String> keys) {
      for (final k in keys) {
        if (map[k] != null) return map[k].toString();
      }
      return '';
    }

    final id     = pick(json, ['id','pk','uuid','message_id']);
    final roomId = pick(json, ['room','chat','room_id','chat_id']);

    // author id / name / avatar
    String authorId = pick(json, ['author','user','sender','from_user','from','author_id','user_id']);

    Map<String, dynamic>? authorObj;
    if (json['author'] is Map) {
      authorObj = Map<String, dynamic>.from(json['author']);
    }
    if (authorId.isEmpty && authorObj != null) {
      authorId = pick(authorObj, ['id','pk','uuid','user_id']);
    }

    String? authorName = json['author_name']?.toString() ?? json['username']?.toString();
    String? avatar = json['avatar']?.toString() ?? json['avatar_url']?.toString();
    if (authorObj != null) {
      authorName ??= (authorObj['nickname'] ?? authorObj['username'] ?? authorObj['name'])?.toString();
      avatar ??= (authorObj['avatar'] ?? authorObj['avatar_url'])?.toString();
    }

    final text = (json['text'] ?? json['message'] ?? json['body'] ?? json['content'] ?? '').toString();

    final createdRaw = (json['created_at'] ?? json['timestamp'] ?? json['date'] ?? json['sent_at'])?.toString()
        ?? DateTime.now().toIso8601String();
    DateTime created;
    try { created = DateTime.parse(createdRaw).toLocal(); } catch (_) { created = DateTime.now(); }

    final replyTo = (json['reply_to'] ?? json['reply_to_id'] ?? json['replyId'])?.toString();

    final List<Attachment> atts = [];
    void addList(dynamic v) {
      if (v is List) {
        for (final e in v) {
          if (e is Map) atts.add(Attachment.fromJson(Map<String, dynamic>.from(e)));
        }
      }
    }
    addList(json['attachments']);
    addList(json['files']);

    final isMine = authorId.toString() == myUserId.toString();

    return ChatMessage(
      id: id,
      roomId: roomId,
      authorId: authorId,
      authorName: authorName,
      avatarUrl: avatar,
      replyToId: replyTo,
      text: text,
      createdAt: created,
      isMine: isMine,
      attachments: atts,
    );
  }
}
