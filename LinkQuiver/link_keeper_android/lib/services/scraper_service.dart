import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/link.dart';

class MetadataResult {
  final String title;
  final String description;
  final String? imageUrl;
  final String content;
  final Priority suggestedPriority;
  final List<String> suggestedTags;
  final bool success;
  final String? error;

  MetadataResult({
    required this.title,
    required this.description,
    required this.content,
    this.imageUrl,
    this.suggestedPriority = Priority.medium,
    this.suggestedTags = const [],
    this.success = true,
    this.error,
  });
}

class ScraperService {
  static final RegExp _urlPattern = RegExp(
    r'(https?:\/\/[^\s<>"\)]+|www\.[^\s<>"\)]+|[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}[^\s<>"\)]*)',
  );

  static Future<MetadataResult> extractMetadata(String rawUrl) async {
    final url = normalizeUrl(rawUrl);
    if (!_isValidUrl(url)) {
      return MetadataResult(
        title: 'Invalid URL',
        description: 'The URL format is invalid',
        content: '',
        success: false,
        error: 'Invalid URL format',
      );
    }

    final uri = Uri.parse(url);
    try {
      final html = await _fetchHtml(uri);
      return extractMetadataFromHtml(html, uri);
    } on TimeoutException {
      return _fallback(uri, 'The source took too long to respond.');
    } on SocketException {
      return _fallback(uri, 'Could not reach the source from this device.');
    } catch (_) {
      return _fallback(uri, 'Saved for later. Extraction can be retried.');
    }
  }

  static String normalizeUrl(String input) {
    final value = _trimUrl(input.trim());
    if (value.isEmpty || value.contains('://')) return value;
    return 'https://$value';
  }

  static String? findFirstUrl(String text) {
    final match = _urlPattern.firstMatch(text);
    if (match == null) return null;
    return normalizeUrl(match.group(0) ?? '');
  }

  static MetadataResult extractMetadataFromHtml(String html, Uri uri) {
    final title = _extractTitle(html, uri);
    final articleText = _extractReadableText(html);
    final description = _extractDescription(html, articleText);
    final content = articleText.isEmpty ? description : articleText;
    final tags = suggestTags('$title $description $content ${uri.host}');
    final priority = suggestPriority(
      '$title $description $content',
      tags: tags,
      publishedAt: _extractPublishedDate(html),
    );

    return MetadataResult(
      title: title,
      description: _summarize(
        content.isEmpty ? description : content,
        title: title,
        tags: tags,
        fallback: description,
      ),
      content: content,
      imageUrl: _extractImage(html),
      suggestedPriority: priority,
      suggestedTags: tags,
    );
  }

  static List<String> suggestTags(String text) {
    final lower = text.toLowerCase();
    final tags = <String>{};
    final taxonomy = <String, List<String>>{
      'AI': [' ai ', 'artificial intelligence', 'llm', 'gpt', 'openai'],
      'Agents': ['agent', 'agentic', 'workflow automation'],
      'Embeddings': ['embedding', 'vector database', 'rag', 'semantic search'],
      'Engineering': ['api', 'flutter', 'kotlin', 'software', 'developer'],
      'Product': ['product', 'roadmap', 'growth', 'user experience'],
      'Finance': ['finance', 'market', 'stock', 'funding', 'revenue'],
      'Career': ['career', 'hiring', 'interview', 'resume', 'leadership'],
      'Research': ['research', 'paper', 'study', 'benchmark', 'analysis'],
      'LinkedIn': ['linkedin.com'],
      'Reddit': ['reddit.com'],
    };

    for (final entry in taxonomy.entries) {
      if (entry.value.any(lower.contains)) tags.add(entry.key);
    }

    if (tags.isEmpty) tags.add('Read Later');
    return tags.take(6).toList();
  }

  static Priority suggestPriority(
    String text, {
    List<String> tags = const [],
    DateTime? publishedAt,
  }) {
    final lower = text.toLowerCase();
    var score = 0;

    const highSignals = [
      'urgent',
      'deadline',
      'breaking',
      'important',
      'security',
      'funding',
      'launch',
      'release',
      'regulation',
      'policy',
      'opportunity',
    ];
    const mediumSignals = [
      'guide',
      'tutorial',
      'analysis',
      'framework',
      'case study',
      'research',
      'report',
    ];

    for (final signal in highSignals) {
      if (lower.contains(signal)) score += 2;
    }
    for (final signal in mediumSignals) {
      if (lower.contains(signal)) score += 1;
    }
    if (tags.any((tag) => tag == 'AI' || tag == 'Finance' || tag == 'Career')) {
      score += 1;
    }
    if (publishedAt != null &&
        DateTime.now().difference(publishedAt).inDays <= 14) {
      score += 1;
    }

    if (score >= 4) return Priority.high;
    if (score <= 0) return Priority.low;
    return Priority.medium;
  }

  static Future<String> _fetchHtml(Uri uri) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent =
          'Mozilla/5.0 (Linux; Android) AppleWebKit/537.36 LinkNest/1.0';
    try {
      final request =
          await client.getUrl(uri).timeout(const Duration(seconds: 8));
      request.followRedirects = true;
      final response =
          await request.close().timeout(const Duration(seconds: 12));
      if (response.statusCode < 200 || response.statusCode >= 400) {
        throw const SocketException('Bad response');
      }

      final builder = StringBuffer();
      var read = 0;
      await for (final chunk in response.transform(utf8.decoder)) {
        read += chunk.length;
        builder.write(chunk);
        if (read > 700000) break;
      }
      return builder.toString();
    } finally {
      client.close(force: true);
    }
  }

  static MetadataResult _fallback(Uri uri, String message) {
    final title = _domainTitle(uri);
    final tags = suggestTags('${uri.host} ${uri.path}');
    return MetadataResult(
      title: title,
      description: message,
      content: '',
      suggestedPriority: suggestPriority(title, tags: tags),
      suggestedTags: tags,
      success: true,
    );
  }

  static String _extractTitle(String html, Uri uri) {
    final ogTitle = _metaContent(html, 'property', 'og:title');
    final twitterTitle = _metaContent(html, 'name', 'twitter:title');
    final titleMatch = RegExp(
      r'<title[^>]*>(.*?)<\/title>',
      caseSensitive: false,
      dotAll: true,
    ).firstMatch(html);
    final title = ogTitle ?? twitterTitle ?? titleMatch?.group(1);
    final cleaned = _cleanText(title ?? '');
    return _compactTitle(cleaned.isEmpty ? _domainTitle(uri) : cleaned, uri);
  }

  static String _extractDescription(String html, String articleText) {
    final meta = _metaContent(html, 'name', 'description') ??
        _metaContent(html, 'property', 'og:description') ??
        _metaContent(html, 'name', 'twitter:description');
    final cleaned = _cleanText(meta ?? '');
    if (cleaned.isNotEmpty) return cleaned;
    return _summarize(articleText);
  }

  static String? _extractImage(String html) {
    return _metaContent(html, 'property', 'og:image') ??
        _metaContent(html, 'name', 'twitter:image');
  }

  static DateTime? _extractPublishedDate(String html) {
    final raw = _metaContent(html, 'property', 'article:published_time') ??
        _metaContent(html, 'name', 'date') ??
        _metaContent(html, 'name', 'pubdate');
    if (raw == null) return null;
    return DateTime.tryParse(raw);
  }

  static String? _metaContent(String html, String attr, String value) {
    final pattern = RegExp(
      '<meta[^>]+$attr=["\\\']$value["\\\'][^>]+content=["\\\']([^"\\\']+)["\\\'][^>]*>',
      caseSensitive: false,
    );
    final reversePattern = RegExp(
      '<meta[^>]+content=["\\\']([^"\\\']+)["\\\'][^>]+$attr=["\\\']$value["\\\'][^>]*>',
      caseSensitive: false,
    );
    return _decodeHtml(pattern.firstMatch(html)?.group(1) ??
        reversePattern.firstMatch(html)?.group(1) ??
        '');
  }

  static String _extractReadableText(String html) {
    final cleanedHtml = html
        .replaceAll(
          RegExp(r'<script[^>]*>.*?<\/script>',
              caseSensitive: false, dotAll: true),
          ' ',
        )
        .replaceAll(
          RegExp(r'<style[^>]*>.*?<\/style>',
              caseSensitive: false, dotAll: true),
          ' ',
        )
        .replaceAll(
          RegExp(r'<noscript[^>]*>.*?<\/noscript>',
              caseSensitive: false, dotAll: true),
          ' ',
        )
        .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), ' ');

    final blocks = <String>[];
    final blockPattern = RegExp(
      r'<(h[1-3]|p|li|blockquote|figcaption)[^>]*>(.*?)<\/\1>',
      caseSensitive: false,
      dotAll: true,
    );
    for (final match in blockPattern.allMatches(cleanedHtml)) {
      final block = _cleanLine(match.group(2) ?? '');
      if (_isReadableBlock(block)) blocks.add(block);
      if (blocks.length >= 60) break;
    }

    if (blocks.isEmpty) {
      final fallback = cleanedHtml
          .replaceAll(
            RegExp(r'<(br|/p|/li|/h[1-3]|/blockquote)[^>]*>',
                caseSensitive: false),
            '\n',
          )
          .replaceAll(RegExp(r'<[^>]+>'), ' ');
      return _limitWords(_cleanText(fallback), 900);
    }

    return _limitWords(blocks.join('\n\n'), 900);
  }

  static String _summarize(
    String text, {
    String title = '',
    List<String> tags = const [],
    String fallback = '',
  }) {
    final cleaned = _cleanText(text);
    if (cleaned.isEmpty) return _cleanText(fallback);
    if (cleaned.length <= 420) return cleaned;
    final sentences = cleaned.split(RegExp(r'(?<=[.!?])\s+'));
    final keywords = _summaryKeywords('$title ${tags.join(' ')} $cleaned');
    final ranked = <_RankedSentence>[];

    for (var i = 0; i < sentences.length; i++) {
      final sentence = sentences[i].trim();
      final words = sentence.split(RegExp(r'\s+')).length;
      if (sentence.length < 45 || words < 7) continue;
      if (sentence.length > 320) continue;

      final lower = sentence.toLowerCase();
      var score = 0.0;
      for (final keyword in keywords) {
        if (lower.contains(keyword)) score += 2;
      }
      if (RegExp(r'\d').hasMatch(sentence)) score += 1.2;
      if (lower.contains('because') ||
          lower.contains('therefore') ||
          lower.contains('announced') ||
          lower.contains('shows') ||
          lower.contains('means')) {
        score += 1.4;
      }
      if (i < 6) score += 1.0;
      if (i > sentences.length * 0.75) score -= 0.8;
      ranked.add(_RankedSentence(sentence, i, score));
    }

    ranked.sort((a, b) => b.score.compareTo(a.score));
    final selected = ranked.take(4).toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    final summary = <String>[];
    var length = 0;
    for (final item in selected) {
      if (length + item.text.length > 520 && summary.isNotEmpty) break;
      summary.add(item.text);
      length += item.text.length;
      if (summary.length >= 3) break;
    }

    final result = summary.join(' ');
    return result.isEmpty ? '${cleaned.substring(0, 417)}...' : result;
  }

  static List<String> _summaryKeywords(String text) {
    const stopWords = {
      'about',
      'after',
      'also',
      'because',
      'been',
      'being',
      'from',
      'have',
      'into',
      'more',
      'that',
      'their',
      'there',
      'these',
      'they',
      'this',
      'with',
      'will',
      'your',
    };
    final counts = <String, int>{};
    for (final match in RegExp(r'[a-zA-Z][a-zA-Z-]{3,}').allMatches(text)) {
      final word = match.group(0)!.toLowerCase();
      if (stopWords.contains(word)) continue;
      counts[word] = (counts[word] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries.take(12).map((entry) => entry.key).toList();
  }

  static String _cleanText(String text) {
    return _decodeHtml(_removeHydrationNoise(text))
        .replaceAll(RegExp(r'[ \t\r\f\v]+'), ' ')
        .replaceAll(RegExp(r' *\n *'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .replaceAll(' | ', ' - ')
        .trim();
  }

  static String _cleanLine(String html) {
    return _cleanText(html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ' '));
  }

  static String _removeHydrationNoise(String text) {
    return text
        .replaceAll(
            RegExp(r'Instagram\s*\{"require".*$',
                caseSensitive: false, dotAll: true),
            '')
        .replaceAll(
            RegExp(r'\{"require":\[\["ScheduledServerJS".*$',
                caseSensitive: false, dotAll: true),
            '')
        .replaceAll(RegExp(r'ScheduledServerJS.*$', dotAll: true), '')
        .replaceAll(RegExp(r'__bbox.*$', dotAll: true), '');
  }

  static String _decodeHtml(String text) {
    final decoded = text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&nbsp;', ' ');
    return decoded.replaceAllMapped(RegExp(r'&#x([0-9a-fA-F]+);'), (match) {
      final code = int.tryParse(match.group(1)!, radix: 16);
      return code == null ? match.group(0)! : String.fromCharCode(code);
    }).replaceAllMapped(RegExp(r'&#([0-9]+);'), (match) {
      final code = int.tryParse(match.group(1)!);
      return code == null ? match.group(0)! : String.fromCharCode(code);
    });
  }

  static String _compactTitle(String title, Uri uri) {
    final withoutSite = title
        .replaceAll(RegExp(r'\s+on\s+Instagram:.*$', caseSensitive: false), '')
        .replaceAll(
            RegExp(r'\s*[-|•]\s*(Instagram|LinkedIn|Reddit).*$',
                caseSensitive: false),
            '')
        .replaceAll(RegExp(r':\s*".*$', dotAll: true), '')
        .replaceAll(RegExp(r':\s+.*$', dotAll: true), '');
    final words = _cleanText(withoutSite)
        .split(RegExp(r'\s+'))
        .where((word) => word.trim().isNotEmpty)
        .toList();
    if (words.isEmpty) return _domainTitle(uri);
    final count = words.length < 4 ? words.length : 5;
    return words.take(count).join(' ');
  }

  static String _trimUrl(String url) {
    return url.replaceAll(RegExp(r'''[),.;\]>"']+$'''), '');
  }

  static bool _isReadableBlock(String text) {
    if (text.length < 24) return false;
    if (text.startsWith('{') || text.startsWith('[')) return false;
    final punctuationCount = RegExp(r'[{}[\]":,]').allMatches(text).length;
    if (punctuationCount > text.length * 0.18) return false;
    final words = text.split(RegExp(r'\s+')).length;
    return words >= 4;
  }

  static String _limitWords(String text, int limit) {
    final chunks = text.split(RegExp(r'(\s+)'));
    final words = <String>[];
    var count = 0;
    for (final chunk in chunks) {
      if (chunk.trim().isNotEmpty) count++;
      if (count > limit) break;
      words.add(chunk);
    }
    return words.join().trim();
  }

  static String _domainTitle(Uri uri) {
    final host = uri.host.replaceFirst('www.', '');
    if (host.isEmpty) return uri.toString();
    return host
        .split('.')
        .first
        .split('-')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  static bool _isValidUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.isAbsolute && (uri.scheme == 'http' || uri.scheme == 'https');
    } catch (_) {
      return false;
    }
  }
}

class _RankedSentence {
  final String text;
  final int index;
  final double score;

  const _RankedSentence(this.text, this.index, this.score);
}
