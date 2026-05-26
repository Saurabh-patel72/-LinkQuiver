import 'dart:async';

import 'package:flutter/material.dart';

import '../models/link.dart';
import '../screens/ai_settings_screen.dart';
import '../services/ai_enrichment_service.dart';
import '../services/ai_preferences.dart';
import '../services/database_service.dart';
import '../services/local_llm_service.dart';
import '../theme/app_theme.dart';

class AiSummaryCard extends StatefulWidget {
  final SavedLink link;

  const AiSummaryCard({
    super.key,
    required this.link,
  });

  @override
  State<AiSummaryCard> createState() => _AiSummaryCardState();
}

class _AiSummaryCardState extends State<AiSummaryCard> {
  final _db = DatabaseService();
  final _prefs = AiPreferences();

  StreamSubscription<int>? _sub;
  SavedLink? _link;
  AiConfig? _config;
  bool _busy = false;
  String? _error;

  int? get _linkId => widget.link.id;

  @override
  void initState() {
    super.initState();
    _link = widget.link;
    _loadConfig();
    _sub = AiEnrichmentService.instance.updatedLinks.listen((id) {
      final linkId = _linkId;
      if (linkId == null || id != linkId) return;
      _reloadLink();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _loadConfig() async {
    final cfg = await _prefs.load();
    if (mounted) setState(() => _config = cfg);
  }

  Future<void> _reloadLink() async {
    final linkId = _linkId;
    if (linkId == null) return;
    final fresh = await _db.getLinkById(linkId);
    if (!mounted) return;
    if (fresh != null) setState(() => _link = fresh);
  }

  Future<void> _runEnrichment() async {
    final linkId = _linkId;
    if (linkId == null) return;

    final cfg = _config ?? await _prefs.load();
    if (!cfg.isReady) {
      if (mounted) {
        setState(() => _error = 'Select a GGUF model in settings first.');
      }
      return;
    }

    if (!LocalLlmService.instance.isAndroid) {
      if (mounted) {
        setState(() => _error = 'On-device AI is Android-only in this build.');
      }
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AiEnrichmentService.instance.enrichNow(linkId);
      await _reloadLink();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final link = _link ?? widget.link;
    final cfg = _config;
    final hasSummary = link.aiSummary?.trim().isNotEmpty == true;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceTint,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.auto_awesome, color: AppTheme.secondaryColor),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasSummary ? 'AI Summary' : 'Generate AI Summary',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            hasSummary
                ? link.aiSummary!.trim()
                : 'Create an offline summary, tags, and importance rating using your on-device GGUF model.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: AppTheme.highPriority),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy
                      ? null
                      : () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const AiSettingsScreen(),
                            ),
                          );
                          await _loadConfig();
                        },
                  icon: const Icon(Icons.settings_outlined),
                  label: const Text('Settings'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed:
                      _busy || cfg == null || !cfg.isReady ? null : _runEnrichment,
                  icon: const Icon(Icons.bolt_outlined),
                  label: Text(hasSummary ? 'Regenerate' : 'Generate'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
