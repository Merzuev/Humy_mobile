import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../providers/chat_provider.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../providers/auth_provider.dart';
import '../../models/message.dart';
import '../../models/attachment.dart';
import '../../services/dm_service.dart';

class ChatRoomScreen extends StatefulWidget {
  final String roomId;
  final String title;
  const ChatRoomScreen({super.key, required this.roomId, required this.title});

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _scroll = ScrollController();
  final _inputCtrl = TextEditingController();
  final _picker = ImagePicker();

  ChatProvider? _provider;

  @override
  void initState() {
    super.initState();
    // Создаём локальный ChatProvider на основе текущего AuthProvider
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final provider = ChatProvider(
        chat: ChatService(api: auth.api, auth: auth),
        storage: StorageService(),
        auth: auth,
      );
      _provider = provider;
      provider.openRoom(widget.roomId);

      _scroll.addListener(() {
        if (_scroll.position.pixels <= 80) provider.loadOlder();
      });

      setState(() {}); // чтобы обернуть экран в ChangeNotifierProvider.value
    });
  }

  @override
  void dispose() {
    _inputCtrl.dispose();
    _scroll.dispose();
    _provider?.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) return;
    final p = context.read<ChatProvider>();
    _inputCtrl.clear();
    await p.sendText(text);
    _scrollToBottom();
  }

  Future<void> _pickImages() async {
    final xfiles = await _picker.pickMultiImage(imageQuality: 85);
    if (xfiles.isEmpty) return;
    final files = xfiles.map((x) => File(x.path)).toList();
    await context.read<ChatProvider>().sendFiles(
      files,
      text: _inputCtrl.text.trim().isEmpty ? null : _inputCtrl.text.trim(),
    );
    _inputCtrl.clear();
    _scrollToBottom();
  }

  Future<void> _pickVideo() async {
    final xfile = await _picker.pickVideo(source: ImageSource.gallery);
    if (xfile == null) return;
    await context.read<ChatProvider>().sendFiles(
      [File(xfile.path)],
      text: _inputCtrl.text.trim().isEmpty ? null : _inputCtrl.text.trim(),
    );
    _inputCtrl.clear();
    _scrollToBottom();
  }

  Future<void> _pickAudioFile() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['m4a', 'aac', 'mp3', 'wav', 'ogg'],
    );
    if (res == null || res.files.isEmpty) return;
    final files = res.files.where((f) => f.path != null).map((f) => File(f.path!)).toList();
    if (files.isEmpty) return;
    await context.read<ChatProvider>().sendFiles(
      files,
      text: _inputCtrl.text.trim().isEmpty ? null : _inputCtrl.text.trim(),
    );
    _inputCtrl.clear();
    _scrollToBottom();
  }

  void _openAttachSheet() {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Фото'),
              onTap: () {
                Navigator.pop(context);
                _pickImages();
              },
            ),
            ListTile(
              leading: const Icon(Icons.video_library_outlined),
              title: const Text('Видео'),
              onTap: () {
                Navigator.pop(context);
                _pickVideo();
              },
            ),
            ListTile(
              leading: const Icon(Icons.audiotrack_outlined),
              title: const Text('Аудио (файл)'),
              onTap: () {
                Navigator.pop(context);
                _pickAudioFile();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _toast(String s) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s)));

  void _setReply(ChatMessage m) => context.read<ChatProvider>().setReplyTo(m);

  // Переход в ЛС (на существующий тред или с автосозданием/фолбэком dm:me:peer)
  Future<void> _toDirect(ChatMessage m) async {
    if (m.isMine || m.authorId == null) {
      _toast('Это вы 😉');
      return;
    }
    final auth = context.read<AuthProvider>();
    final dmService = DmService(api: auth.api, auth: auth);
    try {
      final threadId = await dmService.ensureThreadWithUser(m.authorId!);
      final title = (m.authorName != null && m.authorName!.isNotEmpty)
          ? m.authorName!
          : 'Пользователь ${m.authorId}';
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (_) => ChatRoomScreen(roomId: threadId, title: title),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _toast('Ошибка ЛС: ${e is Exception ? e.toString() : '$e'}');
    }
  }

  void _openUserActions(ChatMessage m) {
    // Для своих сообщений — упрощённое меню без «добавить в друзья/ЛС»
    if (m.isMine) {
      showModalBottomSheet(
        context: context,
        builder: (_) => SafeArea(
          child: Wrap(
            children: [
              if (m.text.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.copy_all_outlined),
                  title: const Text('Скопировать текст'),
                  onTap: () {
                    Navigator.pop(context);
                    Clipboard.setData(ClipboardData(text: m.text));
                    _toast('Скопировано');
                  },
                ),
              ListTile(
                leading: const Icon(Icons.reply),
                title: const Text('Ответить'),
                onTap: () {
                  Navigator.pop(context);
                  _setReply(m);
                },
              ),
            ],
          ),
        ),
      );
      return;
    }

    // Для чужих сообщений — расширенное меню
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.person_add_alt),
              title: const Text('Добавить в друзья'),
              onTap: () async {
                Navigator.pop(context);
                final auth = context.read<AuthProvider>();
                final dm = DmService(api: auth.api, auth: auth);
                final ok = await dm.setFriend(m.authorId!, true);
                _toast(ok ? 'Запрос отправлен' : 'Не удалось добавить в друзья');
              },
            ),
            ListTile(
              leading: const Icon(Icons.block_outlined),
              title: const Text('Заблокировать'),
              onTap: () async {
                Navigator.pop(context);
                final auth = context.read<AuthProvider>();
                final dm = DmService(api: auth.api, auth: auth);
                final ok = await dm.setBlocked(m.authorId!, true);
                _toast(ok ? 'Пользователь заблокирован' : 'Не удалось заблокировать');
              },
            ),
            ListTile(
              leading: const Icon(Icons.chat_bubble_outline),
              title: const Text('Личное сообщение'),
              onTap: () async {
                Navigator.pop(context);
                await _toDirect(m);
              },
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Профиль'),
              onTap: () {
                Navigator.pop(context);
                _toast('Профиль позже');
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = _provider;
    if (provider == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return ChangeNotifierProvider.value(
      value: provider,
      child: Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Column(
          children: [
            Expanded(
              child: Consumer<ChatProvider>(
                builder: (_, chat, __) {
                  if (chat.error != null && chat.messages.isEmpty && !chat.isLoading) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          chat.error!,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    );
                  }
                  // автоскролл вниз после первой загрузки/отправки
                  WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

                  final loaderOffset = chat.isLoading ? 1 : 0;
                  return ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                    itemCount: chat.messages.length + loaderOffset,
                    itemBuilder: (_, i) {
                      if (chat.isLoading && i == 0) {
                        return const Padding(
                          padding: EdgeInsets.all(8),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        );
                      }
                      final m = chat.messages[i - loaderOffset];
                      return _MessageBubble(
                        message: m,
                        onAvatarTap: () => _openUserActions(m),
                        onReply: () => _setReply(m),
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Consumer<ChatProvider>(
              builder: (_, chat, __) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (chat.replyTo != null)
                      Container(
                        margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.reply, size: 18),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                chat.replyTo!.text,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => chat.setReplyTo(null),
                            ),
                          ],
                        ),
                      ),
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                        child: Row(
                          children: [
                            IconButton(onPressed: _openAttachSheet, icon: const Icon(Icons.add_circle_outline)),
                            Expanded(
                              child: TextField(
                                controller: _inputCtrl,
                                minLines: 1,
                                maxLines: 5,
                                decoration: const InputDecoration(hintText: 'Сообщение...'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton.filled(
                              onPressed: chat.isSending ? null : _send,
                              icon: chat.isSending
                                  ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                                  : const Icon(Icons.send),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final VoidCallback onAvatarTap;
  final VoidCallback onReply;

  const _MessageBubble({
    required this.message,
    required this.onAvatarTap,
    required this.onReply,
  });

  @override
  Widget build(BuildContext context) {
    final isMine = message.isMine;
    final bubbleColor = isMine
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.surface;
    final textColor = isMine
        ? Theme.of(context).colorScheme.onPrimary
        : Theme.of(context).colorScheme.onSurface;

    final radius = BorderRadius.only(
      topLeft: const Radius.circular(16),
      topRight: const Radius.circular(16),
      bottomLeft: Radius.circular(isMine ? 16 : 4),
      bottomRight: Radius.circular(isMine ? 4 : 16),
    );

    final avatar = GestureDetector(
      onTap: onAvatarTap,
      child: CircleAvatar(
        radius: 16,
        backgroundImage: (message.avatarUrl != null && message.avatarUrl!.isNotEmpty)
            ? NetworkImage(message.avatarUrl!)
            : null,
        child: (message.avatarUrl == null || message.avatarUrl!.isEmpty)
            ? const Icon(Icons.person, size: 18)
            : null,
      ),
    );

    final headerName = !isMine && (message.authorName?.isNotEmpty ?? false)
        ? Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        message.authorName!,
        style: Theme.of(context).textTheme.labelMedium,
      ),
    )
        : const SizedBox.shrink();

    final replyPreview = message.replyToId != null
        ? Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.reply, size: 16, color: textColor.withOpacity(0.8)),
          const SizedBox(width: 6),
          Text(
            'Ответ на сообщение',
            style: TextStyle(fontSize: 12, color: textColor.withOpacity(0.8)),
          ),
        ],
      ),
    )
        : const SizedBox.shrink();

    final contentWidgets = <Widget>[];
    if (message.text.isNotEmpty) {
      contentWidgets.add(Text(message.text, style: TextStyle(color: textColor)));
    }
    for (final att in message.attachments) {
      switch (att.type) {
        case AttachmentType.image:
          contentWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(att.url, width: 220, height: 220, fit: BoxFit.cover),
              ),
            ),
          );
          break;
        case AttachmentType.video:
          contentWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 220,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.black12,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Icon(Icons.play_circle_outline, size: 42),
              ),
            ),
          );
          break;
        case AttachmentType.audio:
          contentWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: const [
                  Icon(Icons.audiotrack),
                  SizedBox(width: 8),
                  Text('Аудиосообщение'),
                ],
              ),
            ),
          );
          break;
        case AttachmentType.file:
          contentWidgets.add(
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.insert_drive_file_outlined),
                  const SizedBox(width: 8),
                  Text(att.name ?? 'Файл', style: TextStyle(color: textColor)),
                ],
              ),
            ),
          );
          break;
      }
    }

    final bubble = GestureDetector(
      onLongPress: onReply,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 320),
        decoration: BoxDecoration(color: bubbleColor, borderRadius: radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            headerName,
            replyPreview,
            ...contentWidgets,
          ],
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: isMine ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: isMine
            ? [Flexible(child: bubble), const SizedBox(width: 6), avatar]
            : [avatar, const SizedBox(width: 6), Flexible(child: bubble)],
      ),
    );
  }
}
