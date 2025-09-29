class DmThread {
  final String id;          // id комнаты/чата
  final String? peerId;     // собеседник
  final String title;       // имя собеседника/треда
  final String? avatarUrl;
  final String? lastText;
  final DateTime? lastAt;
  final int unread;

  DmThread({
    required this.id,
    required this.title,
    this.peerId,
    this.avatarUrl,
    this.lastText,
    this.lastAt,
    this.unread = 0,
  });

  // Гибкий парсер под разные бэкенды
  factory DmThread.fromJson(Map<String, dynamic> j) {
    String pickS(Map m, List<String> keys, [String def = '']) {
      for (final k in keys) {
        final v = m[k];
        if (v == null) continue;
        return v.toString();
      }
      return def;
    }

    DateTime? pickDate(Map m, List<String> keys) {
      for (final k in keys) {
        final v = m[k];
        if (v == null) continue;
        try { return DateTime.parse(v.toString()).toLocal(); } catch (_) {}
      }
      return null;
    }

    final id = pickS(j, ['id','pk','uuid','room','chat','room_id','chat_id']);
    String? peerId = pickS(j, ['peer','user','peer_id','user_id','with_user']);
    String title   = pickS(j, ['title','name','label'], '');
    String? avatar = pickS(j, ['avatar','avatar_url'], '');
    String? last   = pickS(j, ['last_text','last_message','preview','snippet','last'], '');
    DateTime? lastAt = pickDate(j, ['last_at','updated_at','modified','last_time']);

    // Если пришел объект peer
    if ((j['peer'] is Map) || (j['user'] is Map) || (j['with_user'] is Map)) {
      final m = Map<String, dynamic>.from(
          (j['peer'] ?? j['user'] ?? j['with_user']) as Map
      );
      peerId = pickS(m, ['id','pk','uuid','user_id']);
      title  = title.isEmpty ? pickS(m, ['nickname','username','name','title'], 'User') : title;
      final av = pickS(m, ['avatar','avatar_url']);
      if (av.isNotEmpty) avatar = av;
    }

    final unread = int.tryParse(pickS(j, ['unread','unread_count','unreadMessages'], '0')) ?? 0;

    return DmThread(
      id: id,
      peerId: (peerId?.isEmpty ?? true) ? null : peerId,
      title: title.isEmpty ? 'Диалог' : title,
      avatarUrl: (avatar?.isEmpty ?? true) ? null : avatar,
      lastText: (last?.isEmpty ?? true) ? null : last,
      lastAt: lastAt,
      unread: unread,
    );
  }
}
