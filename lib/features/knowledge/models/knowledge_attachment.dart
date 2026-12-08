class KnowledgeAttachment {
  final String id, entryId, fileName, filePath;
  final String? mimeType;
  final int fileSize;
  final DateTime createdAt;
  const KnowledgeAttachment({
    required this.id,
    required this.entryId,
    required this.fileName,
    required this.filePath,
    this.mimeType,
    required this.fileSize,
    required this.createdAt,
  });
  factory KnowledgeAttachment.fromMap(Map<String, Object?> map) =>
      KnowledgeAttachment(
        id: map['id'] as String,
        entryId: map['entry_id'] as String,
        fileName: map['file_name'] as String,
        filePath: map['file_path'] as String,
        mimeType: map['mime_type'] as String?,
        fileSize: map['file_size'] as int? ?? 0,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}

class KnowledgeLink {
  final String id, entryId, title, url;
  final DateTime createdAt;
  const KnowledgeLink({
    required this.id,
    required this.entryId,
    required this.title,
    required this.url,
    required this.createdAt,
  });
  factory KnowledgeLink.fromMap(Map<String, Object?> map) => KnowledgeLink(
    id: map['id'] as String,
    entryId: map['entry_id'] as String,
    title: map['title'] as String,
    url: map['url'] as String,
    createdAt: DateTime.parse(map['created_at'] as String),
  );
}
