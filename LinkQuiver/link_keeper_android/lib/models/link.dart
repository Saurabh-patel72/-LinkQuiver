enum Priority { high, medium, low }

class SavedLink {
  int? id;
  String url;
  String title;
  String? description;
  String? content;
  String? imageUrl;
  String? aiSummary;
  Priority priority;
  String? tags;
  DateTime? createdAt;
  DateTime? updatedAt;

  SavedLink({
    this.id,
    required this.url,
    required this.title,
    this.description,
    this.content,
    this.imageUrl,
    this.aiSummary,
    this.priority = Priority.medium,
    this.tags,
    this.createdAt,
    this.updatedAt,
  });

  // Convert to Map for database storage
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'url': url,
      'title': title,
      'description': description,
      'content': content,
      'image_url': imageUrl,
      'ai_summary': aiSummary,
      'priority': priority.toString().split('.').last,
      'tags': tags,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
    };
  }

  // Create from database map
  factory SavedLink.fromMap(Map<String, dynamic> map) {
    return SavedLink(
      id: map['id'],
      url: map['url'],
      title: map['title'],
      description: map['description'],
      content: map['content'],
      imageUrl: map['image_url'],
      aiSummary: map['ai_summary'],
      priority: Priority.values.firstWhere(
        (p) => p.toString().split('.').last == map['priority'],
        orElse: () => Priority.medium,
      ),
      tags: map['tags'],
      createdAt:
          map['created_at'] != null ? DateTime.parse(map['created_at']) : null,
      updatedAt:
          map['updated_at'] != null ? DateTime.parse(map['updated_at']) : null,
    );
  }

  // CopyWith method for immutability
  SavedLink copyWith({
    int? id,
    String? url,
    String? title,
    String? description,
    String? content,
    String? imageUrl,
    String? aiSummary,
    Priority? priority,
    String? tags,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SavedLink(
      id: id ?? this.id,
      url: url ?? this.url,
      title: title ?? this.title,
      description: description ?? this.description,
      content: content ?? this.content,
      imageUrl: imageUrl ?? this.imageUrl,
      aiSummary: aiSummary ?? this.aiSummary,
      priority: priority ?? this.priority,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  String get priorityString {
    return priority.toString().split('.').last.toUpperCase();
  }

  List<String> getTags() {
    if (tags == null || tags!.isEmpty) return [];
    return tags!.split(',').map((t) => t.trim()).toList();
  }
}
