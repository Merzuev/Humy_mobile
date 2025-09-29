enum NodeType { folder, chat }

class WorldNode {
  final String id;
  final String title;
  final NodeType type;
  final String? parentId;

  const WorldNode({
    required this.id,
    required this.title,
    required this.type,
    this.parentId,
  });

  /// Универсальный парсер узла + извлечение parent, даже если он объектом
  factory WorldNode.fromJson(Map<String, dynamic> json) {
    final id = '${json['id'] ?? json['pk'] ?? json['uuid'] ?? json['room_id'] ?? json['chat_id'] ?? ''}';

    final title = (json['title'] ??
        json['name'] ??
        json['label'] ??
        json['display_name'] ??
        'Untitled')
        .toString();

    // parent может быть строкой/числом или объектом { id/uuid/... }
    String? _extractParent(dynamic v) {
      if (v == null) return null;
      if (v is String) return v;
      if (v is num) return v.toString();
      if (v is Map) {
        final m = Map<String, dynamic>.from(v);
        return (m['id'] ?? m['uuid'] ?? m['pk'] ?? m['folder_id'] ?? m['parent_id'])?.toString();
      }
      return null;
    }

    final parentId = _extractParent(
      json['parent'] ??
          json['parent_id'] ??
          json['folder'] ??
          json['folder_id'] ??
          json['parentUuid'] ??
          json['parent_uuid'] ??
          json['parentId'],
    );

    // Определяем тип
    String? t = (json['type'] ??
        json['kind'] ??
        json['node_type'] ??
        json['item_type'] ??
        json['entity_type'])
        ?.toString()
        .toLowerCase();

    final isChatBool = (json['is_chat'] == true) ||
        (json['is_room'] == true) ||
        (json['chat'] == true);

    final hasChatHints = json.containsKey('room_id') ||
        json.containsKey('chat_id') ||
        json.containsKey('last_message') ||
        json.containsKey('members') ||
        json.containsKey('unread_count') ||
        json.containsKey('messages_count');

    final NodeType type = (isChatBool ||
        hasChatHints ||
        t == 'chat' ||
        t == 'room' ||
        t == 'channel' ||
        t == 'conversation' ||
        t == 'group')
        ? NodeType.chat
        : NodeType.folder;

    return WorldNode(id: id, title: title, type: type, parentId: parentId);
  }

  /// Копия с заменой типа (когда знаем, что это пришло с "чатового" эндпоинта)
  WorldNode asType(NodeType forced) =>
      WorldNode(id: id, title: title, type: forced, parentId: parentId);
}
