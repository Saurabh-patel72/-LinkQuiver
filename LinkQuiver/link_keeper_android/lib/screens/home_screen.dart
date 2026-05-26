import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/link.dart';
import '../services/ai_enrichment_service.dart';
import '../services/database_service.dart';
import '../services/scraper_service.dart';
import '../services/share_intent_service.dart';
import '../services/telemetry_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ai_summary_card.dart';
import '../widgets/link_card.dart';
import 'ai_settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final database = DatabaseService();
  final searchController = TextEditingController();
  StreamSubscription<int>? _aiUpdatesSub;
  List<SavedLink> links = [];
  List<SavedLink> filteredLinks = [];
  Priority? selectedPriority;
  bool isLoading = true;
  Map<String, int> stats = {
    'total': 0,
    'high': 0,
    'medium': 0,
    'low': 0,
  };

  @override
  void initState() {
    super.initState();
    _refresh();
    _aiUpdatesSub = AiEnrichmentService.instance.updatedLinks.listen((_) {
      if (mounted) _refresh();
    });
    ShareIntentService.listen(_handleSharedText);
    WidgetsBinding.instance.addPostFrameCallback((_) => _consumeSharedText());
  }

  @override
  void dispose() {
    searchController.dispose();
    _aiUpdatesSub?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      setState(() => isLoading = true);
      final loadedLinks = await database.getAllLinks();
      final loadedStats = await database.getStats();
      setState(() {
        links = loadedLinks;
        stats = loadedStats;
        _applyFilters();
      });
    } catch (e) {
      _showMessage('Error loading links: $e');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _applyFilters() {
    final query = searchController.text.trim().toLowerCase();
    filteredLinks = links.where((link) {
      if (selectedPriority != null && link.priority != selectedPriority) {
        return false;
      }

      if (query.isEmpty) return true;

      final description = link.description?.toLowerCase() ?? '';
      final tags = link.tags?.toLowerCase() ?? '';
      return link.title.toLowerCase().contains(query) ||
          link.url.toLowerCase().contains(query) ||
          description.contains(query) ||
          tags.contains(query);
    }).toList();

    filteredLinks.sort(_compareByDateThenPriority);
  }

  int _compareByDateThenPriority(SavedLink a, SavedLink b) {
    final aDate = _dateOnly(a.createdAt ?? DateTime(0));
    final bDate = _dateOnly(b.createdAt ?? DateTime(0));
    final dateCompare = bDate.compareTo(aDate);
    if (dateCompare != 0) return dateCompare;

    final priorityCompare =
        _priorityRank(b.priority).compareTo(_priorityRank(a.priority));
    if (priorityCompare != 0) return priorityCompare;

    return (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0));
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  int _priorityRank(Priority priority) {
    switch (priority) {
      case Priority.high:
        return 3;
      case Priority.medium:
        return 2;
      case Priority.low:
        return 1;
    }
  }

  List<_DailyLinkActivity> _buildDailyActivity() {
    final byDate = <DateTime, _DailyLinkActivity>{};
    for (final link in links) {
      final createdAt = link.createdAt;
      if (createdAt == null) continue;
      final date = _dateOnly(createdAt);
      final activity = byDate.putIfAbsent(
        date,
        () => _DailyLinkActivity(date: date),
      );
      activity.add(link.priority);
    }

    final activities = byDate.values.toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return activities;
  }

  void _showActivityCalendar() {
    final activities = _buildDailyActivity();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.35,
        maxChildSize: 0.94,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Save Activity',
                style: Theme.of(context).textTheme.displayMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Daily volume with priority mix',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  _LegendDot(color: AppTheme.highPriority, label: 'High'),
                  SizedBox(width: 12),
                  _LegendDot(color: AppTheme.mediumPriority, label: 'Medium'),
                  SizedBox(width: 12),
                  _LegendDot(color: AppTheme.lowPriority, label: 'Low'),
                ],
              ),
              const SizedBox(height: 18),
              if (activities.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceTint,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: Text(
                    'No saved links yet.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                )
              else
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: activities.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 0.98,
                  ),
                  itemBuilder: (context, index) {
                    return _ActivityDayTile(activity: activities[index]);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _deleteLink(SavedLink link) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete link?'),
        content: Text('Remove "${link.title}" from LinkNest?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed == true && link.id != null) {
      try {
        await database.deleteLink(link.id!);
        await TelemetryService.instance.logEvent('link_deleted');
        await _refresh();
        _showMessage('Link deleted');
      } catch (e) {
        _showMessage('Error: $e');
      }
    }
  }

  Future<void> _consumeSharedText() async {
    final text = await ShareIntentService.consumeInitialText();
    if (text != null && mounted) {
      _handleSharedText(text);
    }
  }

  void _handleSharedText(String text) {
    final url = ScraperService.findFirstUrl(text);
    if (url == null) {
      _showMessage('No link found in the shared text');
      return;
    }
    TelemetryService.instance.logEvent('link_shared_to_app', metadata: {
      'sourceType': _sourceType(url),
    });
    _openEditor(initialUrl: url);
  }

  Future<void> _openEditor({SavedLink? link, String? initialUrl}) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddLinkScreen(
          initialLink: link,
          initialUrl: initialUrl,
        ),
      ),
    );
    await _refresh();
  }

  void _viewLinkContent(SavedLink link) {
    TelemetryService.instance.logEvent('summary_viewed', metadata: {
      'priority': link.priorityString.toLowerCase(),
      'tagCount': link.getTags().length,
      'hasSummary': link.description?.isNotEmpty == true,
      'hasExtractedContent': link.content?.isNotEmpty == true,
    });
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.35,
        maxChildSize: 0.94,
        builder: (context, scrollController) => SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.borderColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(link.title,
                  style: Theme.of(context).textTheme.displayMedium),
              const SizedBox(height: 8),
              Text(
                link.url,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: AppTheme.primaryColor),
              ),
              if (link.imageUrl?.isNotEmpty == true) ...[
                const SizedBox(height: 16),
                GestureDetector(
                  onTap: () => _openImageViewer(link.imageUrl!),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 360),
                      color: AppTheme.surfaceTint,
                      child: Image.network(
                        link.imageUrl!,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 96,
                            width: double.infinity,
                            color: AppTheme.surfaceTint,
                            alignment: Alignment.center,
                            child:
                                const Icon(Icons.image_not_supported_outlined),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              _DetailPill(
                icon: Icons.flag_outlined,
                text: '${link.priorityString} priority',
                color: AppTheme.getPriorityColor(link.priorityString),
              ),
              if (link.createdAt != null) ...[
                const SizedBox(height: 8),
                _DetailPill(
                  icon: Icons.today_outlined,
                  text: DateFormat.yMMMd().format(link.createdAt!),
                  color: AppTheme.subtextColor,
                ),
              ],
              const SizedBox(height: 18),
              Text(
                link.description?.isNotEmpty == true
                    ? link.description!
                    : 'No description saved yet.',
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 16),
              AiSummaryCard(link: link),
              if (link.tags?.isNotEmpty == true) ...[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: link
                      .getTags()
                      .map((tag) => Chip(label: Text(tag)))
                      .toList(),
                ),
              ],
              if (link.content?.isNotEmpty == true) ...[
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 18),
                Text(link.content!,
                    style: Theme.of(context).textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  void _openImageViewer(String imageUrl) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 4,
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Icon(
                      Icons.image_not_supported_outlined,
                      color: Colors.white,
                      size: 42,
                    );
                  },
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _sourceType(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    if (host.contains('linkedin')) return 'linkedin';
    if (host.contains('reddit')) return 'reddit';
    if (host.contains('medium')) return 'medium';
    if (host.contains('substack')) return 'substack';
    if (host.contains('youtube')) return 'youtube';
    return 'web';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LinkNest'),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            onPressed: () => TelemetryService.instance.signOut(),
            icon: const Icon(Icons.logout),
          ),
          IconButton(
            tooltip: 'On-device AI',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AiSettingsScreen()),
              );
              if (mounted) _refresh();
            },
            icon: const Icon(Icons.auto_awesome_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: 'Save activity',
            onPressed: _showActivityCalendar,
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildHeader()),
                  SliverToBoxAdapter(child: _buildSearchAndFilters()),
                  if (filteredLinks.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: _buildEmptyState(),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      sliver: SliverList.builder(
                        itemCount: filteredLinks.length,
                        itemBuilder: (context, index) {
                          final link = filteredLinks[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: LinkCard(
                              link: link,
                              onEdit: () => _openEditor(link: link),
                              onDelete: () => _deleteLink(link),
                              onView: () => _viewLinkContent(link),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openEditor,
        icon: const Icon(Icons.add_link),
        label: const Text('Save'),
      ),
    );
  }

  Widget _buildHeader() {
    final latest = links.isNotEmpty ? links.first.createdAt : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.inkColor,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.secondaryColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.bookmarks_outlined,
                      color: AppTheme.inkColor),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Your quiet link library',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _buildStatItem('Total', stats['total'] ?? 0, Colors.white),
                _buildStatItem(
                    'High', stats['high'] ?? 0, AppTheme.highPriority),
                _buildStatItem(
                    'Med', stats['medium'] ?? 0, AppTheme.mediumPriority),
                _buildStatItem('Low', stats['low'] ?? 0, AppTheme.lowPriority),
              ],
            ),
            if (latest != null) ...[
              const SizedBox(height: 12),
              Text(
                'Last saved ${DateFormat.MMMd().add_jm().format(latest)}',
                style: const TextStyle(color: Color(0xFFC9D4D0), fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String label, int value, Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$value',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 12, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndFilters() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Column(
        children: [
          TextField(
            controller: searchController,
            onChanged: (_) => setState(_applyFilters),
            decoration: InputDecoration(
              hintText: 'Search title, URL, or tag',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        searchController.clear();
                        setState(_applyFilters);
                      },
                      icon: const Icon(Icons.close),
                    ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _priorityChip('All', null),
                _priorityChip('High', Priority.high),
                _priorityChip('Medium', Priority.medium),
                _priorityChip('Low', Priority.low),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _priorityChip(String label, Priority? priority) {
    final selected = selectedPriority == priority;
    final color = priority == null
        ? AppTheme.primaryColor
        : AppTheme.getPriorityColor(priority.toString().split('.').last);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FilterChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        avatar: Icon(
          priority == null ? Icons.all_inbox_outlined : Icons.flag_outlined,
          size: 16,
          color: selected ? Colors.white : color,
        ),
        selectedColor: color,
        labelStyle: TextStyle(color: selected ? Colors.white : color),
        onSelected: (_) {
          setState(() {
            selectedPriority = priority;
            _applyFilters();
          });
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasFilters =
        searchController.text.isNotEmpty || selectedPriority != null;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppTheme.surfaceTint,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              hasFilters ? Icons.manage_search : Icons.add_link,
              size: 34,
              color: AppTheme.primaryColor,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            hasFilters ? 'No matching links' : 'Start your library',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            hasFilters
                ? 'Try a different search or priority filter.'
                : 'Save articles, posts, docs, and references locally on this device.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: hasFilters
                ? () {
                    searchController.clear();
                    setState(() {
                      selectedPriority = null;
                      _applyFilters();
                    });
                  }
                : _openEditor,
            icon: Icon(hasFilters ? Icons.filter_alt_off : Icons.add),
            label: Text(hasFilters ? 'Clear filters' : 'Save first link'),
          ),
        ],
      ),
    );
  }
}

class AddLinkScreen extends StatefulWidget {
  final SavedLink? initialLink;
  final String? initialUrl;

  const AddLinkScreen({super.key, this.initialLink, this.initialUrl});

  @override
  State<AddLinkScreen> createState() => _AddLinkScreenState();
}

class _AddLinkScreenState extends State<AddLinkScreen> {
  final database = DatabaseService();
  final urlController = TextEditingController();
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final tagsController = TextEditingController();
  late Priority selectedPriority;
  String? extractedContent;
  String? extractedImageUrl;
  String? extractionMessage;
  bool isExtracting = false;
  bool isSaving = false;
  Timer? _autoExtractTimer;
  String? _lastAutoExtractUrl;

  bool get isEditing => widget.initialLink != null;

  @override
  void initState() {
    super.initState();
    final link = widget.initialLink;
    urlController.text = link?.url ?? widget.initialUrl ?? '';
    titleController.text = link?.title ?? '';
    descriptionController.text = link?.description ?? '';
    tagsController.text = link?.tags ?? '';
    extractedContent = link?.content;
    extractedImageUrl = link?.imageUrl;
    selectedPriority = link?.priority ?? Priority.medium;
    urlController.addListener(_scheduleAutoExtractForUrlChanges);
    if (link == null && widget.initialUrl != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _extractMetadata());
    }
  }

  @override
  void dispose() {
    _autoExtractTimer?.cancel();
    urlController.dispose();
    titleController.dispose();
    descriptionController.dispose();
    tagsController.dispose();
    super.dispose();
  }

  void _scheduleAutoExtractForUrlChanges() {
    if (isSaving || isExtracting) return;

    final normalized = _normalizeUrl(urlController.text.trim());
    if (normalized.isEmpty) {
      _lastAutoExtractUrl = null;
      _autoExtractTimer?.cancel();
      return;
    }
    if (!_looksLikeFetchableUrl(normalized)) return;
    if (_lastAutoExtractUrl == normalized) return;

    _autoExtractTimer?.cancel();
    _autoExtractTimer = Timer(const Duration(milliseconds: 650), () {
      final current = _normalizeUrl(urlController.text.trim());
      if (current != normalized) return;
      if (!_looksLikeFetchableUrl(current)) return;

      _lastAutoExtractUrl = current;
      _extractMetadata(current).ignore();
    });
  }

  bool _looksLikeFetchableUrl(String url) {
    if (url.isEmpty) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.isAbsolute) return false;
    if (uri.scheme != 'http' && uri.scheme != 'https') return false;
    final host = uri.host.trim();
    if (host.isEmpty) return false;
    if (host == 'localhost') return true;
    return host.contains('.');
  }

  Future<void> _extractMetadata([String? targetUrl]) async {
    final url = _normalizeUrl((targetUrl ?? urlController.text).trim());
    if (url.isEmpty) {
      _showMessage('Please enter a URL');
      return;
    }

    setState(() => isExtracting = true);
    try {
      final result = await ScraperService.extractMetadata(url);
      if (!mounted) return;

      final currentUrl = _normalizeUrl(urlController.text.trim());
      if (currentUrl.isNotEmpty && currentUrl != url) return;

      if (result.success) {
        setState(() {
          urlController.text = url;
          if (titleController.text.trim().isEmpty) {
            titleController.text = result.title;
          }
          if (descriptionController.text.trim().isEmpty ||
              descriptionController.text == extractionMessage) {
            descriptionController.text = result.description;
          }
          if (tagsController.text.trim().isEmpty) {
            tagsController.text = result.suggestedTags.join(', ');
          }
          selectedPriority = result.suggestedPriority;
          extractedContent = result.content;
          extractedImageUrl = result.imageUrl;
          extractionMessage = result.description;
        });
        _showMessage('Link analyzed and tagged');
        await TelemetryService.instance.logEvent('link_analyzed', metadata: {
          'sourceType': _sourceType(url),
          'priority': result.suggestedPriority.name,
          'tagCount': result.suggestedTags.length,
          'hasSummary': result.description.isNotEmpty,
          'hasExtractedContent': result.content.isNotEmpty,
        });
      } else {
        _showMessage(result.error ?? 'Invalid URL');
      }
    } catch (e) {
      _showMessage('Error: $e');
    } finally {
      if (mounted) setState(() => isExtracting = false);
    }
  }

  Future<void> _saveLink() async {
    final url = _normalizeUrl(urlController.text.trim());
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final tags = tagsController.text.trim();

    if (url.isEmpty || title.isEmpty) {
      _showMessage('Please fill in URL and title');
      return;
    }

    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      _showMessage('Use a full URL, for example https://example.com');
      return;
    }

    setState(() => isSaving = true);
    try {
      if (!isEditing || url != widget.initialLink!.url) {
        final exists = await database.linkExists(url);
        if (exists) {
          _showMessage('This link already exists');
          return;
        }
      }

      final now = DateTime.now();
      final link = SavedLink(
        id: widget.initialLink?.id,
        url: url,
        title: title,
        description: description.isEmpty ? null : description,
        content: extractedContent,
        imageUrl: extractedImageUrl,
        aiSummary: widget.initialLink?.aiSummary,
        priority: selectedPriority,
        tags: tags.isEmpty ? null : tags,
        createdAt: widget.initialLink?.createdAt ?? now,
        updatedAt: now,
      );

      if (isEditing) {
        await database.updateLink(link);
      } else {
        final savedId = await database.addLink(link);
        AiEnrichmentService.instance.maybeEnqueueOnSave(savedId).ignore();
      }

      await TelemetryService.instance.logEvent(
        isEditing ? 'link_updated' : 'link_saved',
        metadata: {
          'sourceType': _sourceType(url),
          'priority': selectedPriority.name,
          'tagCount': link.getTags().length,
          'hasSummary': description.isNotEmpty,
          'hasExtractedContent': extractedContent?.isNotEmpty == true,
          'contentWordCount': (extractedContent ?? '')
              .split(RegExp(r'\s+'))
              .where((word) => word.isNotEmpty)
              .length,
        },
      );

      _showMessage(isEditing ? 'Link updated' : 'Link saved');
      if (mounted) Navigator.pop(context);
    } catch (e) {
      _showMessage('Error: $e');
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  String _normalizeUrl(String url) {
    if (url.isEmpty || url.contains('://')) return url;
    return 'https://$url';
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _sourceType(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    if (host.contains('linkedin')) return 'linkedin';
    if (host.contains('reddit')) return 'reddit';
    if (host.contains('medium')) return 'medium';
    if (host.contains('substack')) return 'substack';
    if (host.contains('youtube')) return 'youtube';
    return 'web';
  }

  @override
  Widget build(BuildContext context) {
    final busy = isExtracting || isSaving;
    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Edit Link' : 'Save Link')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.surfaceTint,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.borderColor),
              ),
              child: Row(
                children: [
                  const Icon(Icons.lock_outline, color: AppTheme.primaryColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Saved on this device. No account, sync, or cloud required.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: urlController,
              decoration: InputDecoration(
                labelText: 'URL',
                hintText: 'https://example.com',
                prefixIcon: const Icon(Icons.link),
                suffixIcon: IconButton(
                  tooltip: 'Fill preview',
                  onPressed: busy ? null : _extractMetadata,
                  icon: isExtracting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_fix_high),
                ),
              ),
              enabled: !busy,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Readable title',
                prefixIcon: Icon(Icons.title),
              ),
              enabled: !isSaving,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Why this link matters',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
              enabled: !isSaving,
              minLines: 3,
              maxLines: 5,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<Priority>(
              initialValue: selectedPriority,
              decoration: const InputDecoration(
                labelText: 'Priority',
                prefixIcon: Icon(Icons.flag_outlined),
              ),
              items: Priority.values.map((priority) {
                final label = priority.toString().split('.').last;
                return DropdownMenuItem(
                  value: priority,
                  child: Text(
                    label.toUpperCase(),
                    style: TextStyle(
                      color: AppTheme.getPriorityColor(label),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              }).toList(),
              onChanged: isSaving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => selectedPriority = value);
                      }
                    },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: tagsController,
              decoration: const InputDecoration(
                labelText: 'Tags',
                hintText: 'work, read-later, research',
                prefixIcon: Icon(Icons.local_offer_outlined),
              ),
              enabled: !isSaving,
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSaving ? null : _saveLink,
                icon: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : Icon(
                        isEditing ? Icons.check : Icons.bookmark_add_outlined),
                label: Text(isEditing ? 'Update Link' : 'Save Link'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetailPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const _DetailPill({
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyLinkActivity {
  final DateTime date;
  int high = 0;
  int medium = 0;
  int low = 0;

  _DailyLinkActivity({required this.date});

  int get total => high + medium + low;

  void add(Priority priority) {
    switch (priority) {
      case Priority.high:
        high++;
      case Priority.medium:
        medium++;
      case Priority.low:
        low++;
    }
  }
}

class _ActivityDayTile extends StatelessWidget {
  final _DailyLinkActivity activity;

  const _ActivityDayTile({required this.activity});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  DateFormat.MMMd().format(activity.date),
                  style: const TextStyle(
                    color: AppTheme.textColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${activity.total}',
                style: const TextStyle(
                  color: AppTheme.primaryColor,
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Column(
                children: [
                  _PriorityFillSegment(
                    count: activity.high,
                    total: activity.total,
                    color: AppTheme.highPriority,
                  ),
                  _PriorityFillSegment(
                    count: activity.medium,
                    total: activity.total,
                    color: AppTheme.mediumPriority,
                  ),
                  _PriorityFillSegment(
                    count: activity.low,
                    total: activity.total,
                    color: AppTheme.lowPriority,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'H ${activity.high}  M ${activity.medium}  L ${activity.low}',
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _PriorityFillSegment extends StatelessWidget {
  final int count;
  final int total;
  final Color color;

  const _PriorityFillSegment({
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (count == 0 || total == 0) return const SizedBox.shrink();
    return Expanded(
      flex: count,
      child: Container(color: color),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        const SizedBox(width: 5),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
