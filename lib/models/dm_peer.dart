class DmPeer {
  final String id;
  final String displayName;
  final String? avatarUrl;
  final bool isFriend;
  final bool isBlocked;

  DmPeer({
    required this.id,
    required this.displayName,
    this.avatarUrl,
    this.isFriend = false,
    this.isBlocked = false,
  });

  factory DmPeer.fromJson(Map<String, dynamic> j) {
    String pickS(List<String> keys, [String def = '']) {
      for (final k in keys) {
        final v = j[k];
        if (v == null) continue;
        return v.toString();
      }
      return def;
    }

    bool pickB(List<String> keys) {
      for (final k in keys) {
        final v = j[k];
        if (v is bool) return v;
        if (v is num) return v != 0;
        if (v is String) {
          final s = v.toLowerCase();
          if (['1', 'true', 'yes', 'y'].contains(s)) return true;
          if (['0', 'false', 'no', 'n'].contains(s)) return false;
        }
      }
      return false;
    }

    final id = pickS(['id', 'pk', 'uuid', 'user_id', 'uid']);
    final name = pickS(
      ['nickname', 'username', 'display_name', 'name', 'title', 'label'],
      'Пользователь',
    );
    final avatar = pickS(['avatar', 'avatar_url', 'photo', 'image', 'picture'], '');
    final isFriend = pickB(['is_friend', 'friend', 'following', 'is_following']);
    final isBlocked = pickB(['is_blocked', 'blocked']);

    return DmPeer(
      id: id,
      displayName: name.isEmpty ? 'Пользователь' : name,
      avatarUrl: avatar.isEmpty ? null : avatar,
      isFriend: isFriend,
      isBlocked: isBlocked,
    );
  }
}
