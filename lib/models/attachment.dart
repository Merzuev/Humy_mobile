enum AttachmentType { image, video, audio, file }

class Attachment {
  final String id;
  final String url;     // абсолютный URL до файла
  final String? name;   // отображаемое имя
  final AttachmentType type;

  const Attachment({
    required this.id,
    required this.url,
    required this.type,
    this.name,
  });

  static AttachmentType _guessType(String? mime, String? url) {
    final m = (mime ?? '').toLowerCase();
    final u = (url ?? '').toLowerCase();
    bool ends(String s) => u.endsWith(s);

    if (m.startsWith('image/') || ends('.png') || ends('.jpg') || ends('.jpeg') || ends('.gif') || ends('.webp')) {
      return AttachmentType.image;
    }
    if (m.startsWith('video/') || ends('.mp4') || ends('.mov') || ends('.mkv') || ends('.webm')) {
      return AttachmentType.video;
    }
    if (m.startsWith('audio/') || ends('.m4a') || ends('.aac') || ends('.mp3') || ends('.wav') || ends('.ogg')) {
      return AttachmentType.audio;
    }
    return AttachmentType.file;
  }

  factory Attachment.fromJson(Map<String, dynamic> json) {
    final id = '${json['id'] ?? json['uuid'] ?? json['pk'] ?? json['file_id'] ?? ''}';
    final url = (json['url'] ?? json['file_url'] ?? json['path'] ?? '').toString();
    final name = (json['name'] ?? json['filename'] ?? json['original'] ?? json['title'])?.toString();
    final mime = json['content_type']?.toString();
    return Attachment(id: id, url: url, type: _guessType(mime, url), name: name);
  }
}
