import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:llama_flutter_android/llama_flutter_android.dart';

import '../models/link.dart';
import 'ai_preferences.dart';
import 'database_service.dart';
import 'local_llm_service.dart';
import 'telemetry_service.dart';

class AiEnrichmentService {
  AiEnrichmentService._();

  static final AiEnrichmentService instance = AiEnrichmentService._();

  final _db = DatabaseService();
  final _llm = LocalLlmService.instance;
  final _prefs = AiPreferences();

  final Queue<int> _queue = Queue<int>();
  final Set<int> _queuedIds = <int>{};
  bool _running = false;

  final StreamController<int> _updatedLinks = StreamController<int>.broadcast();
  Stream<int> get updatedLinks => _updatedLinks.stream;

  Future<void> maybeEnqueueOnSave(int linkId) async {
    final config = await _prefs.load();
    if (!config.isReady) return;
    if (!config.autoEnrichOnSave) return;
    enqueue(linkId);
  }

  void enqueue(int linkId) {
    if (_queuedIds.contains(linkId)) return;
    _queuedIds.add(linkId);
    _queue.addLast(linkId);
    if (!_running) {
      unawaited(_drain());
    }
  }

  Future<void> enrichNow(int linkId) async {
    await _enrichLink(linkId);
    _updatedLinks.add(linkId);
  }

  Future<void> _drain() async {
    _running = true;
    try {
      while (_queue.isNotEmpty) {
        final linkId = _queue.removeFirst();
        _queuedIds.remove(linkId);
        try {
          await _enrichLink(linkId);
          _updatedLinks.add(linkId);
        } catch (_) {
          // Best-effort background enrichment. Errors are surfaced only when
          // the user explicitly triggers enrichment.
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _enrichLink(int linkId) async {
    final config = await _prefs.load();
    if (!config.isReady) return;
    if (!_llm.isAndroid) return;

    final link = await _db.getLinkById(linkId);
    if (link == null) return;

    final content = (link.content ?? '').trim();
    final description = (link.description ?? '').trim();

    final inputText = _limitWords(
      content.isNotEmpty ? content : description,
      1100,
    );
    if (inputText.isEmpty) return;

    final prompt = _buildUserPrompt(
      url: link.url,
      title: link.title,
      description: description,
      content: inputText,
      existingTags: link.getTags(),
    );

    final raw = await _llm.generateChat(
      config: config,
      template: 'chatml',
      messages: [
        const ChatMessage(
          role: 'system',
          content:
              'You analyze saved web links. Output ONLY valid JSON with keys: summary, priority, tags.',
        ),
        ChatMessage(role: 'user', content: prompt),
      ],
      maxTokens: 360,
      temperature: 0.2,
      topP: 0.9,
      topK: 40,
      repeatPenalty: 1.12,
    );

    final parsed = _parseJson(raw);
    if (parsed == null) return;

    final summary = (parsed['summary'] as String? ?? '').trim();
    final priorityText = (parsed['priority'] as String? ?? '').trim();
    final tags = _parseTags(parsed['tags']);
    final priority = _parsePriority(priorityText);

    if (summary.isEmpty && tags.isEmpty && priority == null) return;

    final mergedTags = config.allowModelToUpdatePriorityAndTags && tags.isNotEmpty
        ? _mergeTags(link.getTags(), tags, limit: 6)
        : link.getTags();

    final updated = link.copyWith(
      aiSummary: summary.isEmpty ? link.aiSummary : _limitChars(summary, 900),
      priority: config.allowModelToUpdatePriorityAndTags && priority != null
          ? priority
          : link.priority,
      tags: config.allowModelToUpdatePriorityAndTags && mergedTags.isNotEmpty
          ? mergedTags.join(', ')
          : link.tags,
      updatedAt: DateTime.now(),
    );

    await _db.updateLink(updated);

    TelemetryService.instance
        .logEvent('ai_enrichment_completed', metadata: {
          'priority': updated.priority.name,
          'tagCount': updated.getTags().length,
          'hasAiSummary': updated.aiSummary?.isNotEmpty == true,
        })
        .ignore();
  }

  static String _buildUserPrompt({
    required String url,
    required String title,
    required String description,
    required String content,
    required List<String> existingTags,
  }) {
    final tags = existingTags.isEmpty ? '[]' : existingTags.take(8).toList();
    final safeDescription = _limitChars(description, 420);
    final safeContent = _limitChars(content, 5200);
    return '''
Return JSON only.

Task:
1) Write a concise 2-4 sentence summary the user can skim later.
2) Classify importance as: high, medium, or low.
3) Suggest up to 6 short tags (title case), no duplicates.

Input:
url: $url
title: $title
existing_tags: $tags
existing_note_or_description: "$safeDescription"
content: "$safeContent"

Output JSON schema:
{"summary":"...","priority":"high|medium|low","tags":["Tag1","Tag2"]}
''';
  }

  static Map<String, dynamic>? _parseJson(String raw) {
    final cleaned = raw
        .replaceAll('```json', '')
        .replaceAll('```', '')
        .trim();

    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start == -1 || end == -1 || end <= start) return null;

    final candidate = cleaned.substring(start, end + 1);
    try {
      final decoded = jsonDecode(candidate);
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (_) {
      return null;
    }
  }

  static Priority? _parsePriority(String value) {
    final lower = value.toLowerCase();
    if (lower.contains('high')) return Priority.high;
    if (lower.contains('low')) return Priority.low;
    if (lower.contains('med')) return Priority.medium;
    return null;
  }

  static List<String> _parseTags(Object? value) {
    final tags = <String>[];
    if (value is List) {
      for (final item in value) {
        if (item is String) tags.add(item);
      }
    } else if (value is String) {
      tags.addAll(value.split(','));
    }

    final normalized = <String>{};
    for (final tag in tags) {
      final t = tag.trim();
      if (t.isEmpty) continue;
      if (t.length > 28) continue;
      normalized.add(_titleCase(t));
      if (normalized.length >= 6) break;
    }
    return normalized.toList();
  }

  static List<String> _mergeTags(List<String> existing, List<String> suggested,
      {required int limit}) {
    final merged = <String>{};
    for (final tag in existing) {
      final t = tag.trim();
      if (t.isEmpty) continue;
      merged.add(t);
      if (merged.length >= limit) return merged.toList();
    }
    for (final tag in suggested) {
      final t = tag.trim();
      if (t.isEmpty) continue;
      merged.add(t);
      if (merged.length >= limit) break;
    }
    return merged.toList();
  }

  static String _titleCase(String tag) {
    if (tag.length <= 1) return tag.toUpperCase();
    return tag
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) {
      final lower = part.toLowerCase();
      return '${lower[0].toUpperCase()}${lower.substring(1)}';
    }).join(' ');
  }

  static String _limitWords(String text, int maxWords) {
    final chunks = text.split(RegExp(r'(\s+)'));
    final kept = <String>[];
    var count = 0;
    for (final chunk in chunks) {
      if (chunk.trim().isNotEmpty) count++;
      if (count > maxWords) break;
      kept.add(chunk);
    }
    return kept.join().trim();
  }

  static String _limitChars(String text, int maxChars) {
    if (text.length <= maxChars) return text;
    return '${text.substring(0, maxChars)}...';
  }
}
