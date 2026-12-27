class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.content,
    required this.createdAt,
  });

  final String id;

  /// `user` | `assistant`
  final String role;
  final String content;
  final DateTime createdAt;

  bool get isUser => role == 'user';

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
        id: (json['id'] ?? '') as String,
        role: (json['role'] ?? 'user') as String,
        content: (json['content'] ?? '') as String,
        createdAt: json['created_at'] != null
            ? DateTime.parse(json['created_at'] as String)
            : DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        if (id.isNotEmpty) 'id': id,
        'role': role,
        'content': content,
        'created_at': createdAt.toUtc().toIso8601String(),
      };
}
