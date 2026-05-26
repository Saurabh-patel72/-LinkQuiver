import 'package:flutter/material.dart';

import '../models/link.dart';
import '../services/database_service.dart';
import '../services/scraper_service.dart';
import '../theme/app_theme.dart';

class SaveLinkScreen extends StatefulWidget {
  const SaveLinkScreen({super.key});

  @override
  State<SaveLinkScreen> createState() => _SaveLinkScreenState();
}

class _SaveLinkScreenState extends State<SaveLinkScreen> {
  final database = DatabaseService();
  final urlController = TextEditingController();
  final titleController = TextEditingController();
  final noteController = TextEditingController();
  final tagsController = TextEditingController();
  Priority selectedPriority = Priority.medium;
  String? extractedContent;
  bool isSaving = false;

  @override
  void dispose() {
    urlController.dispose();
    titleController.dispose();
    noteController.dispose();
    tagsController.dispose();
    super.dispose();
  }

  Future<void> saveLink() async {
    final url = _normalizeUrl(urlController.text.trim());
    var title = titleController.text.trim();

    if (url.isEmpty) {
      _showMessage('Please enter a URL');
      return;
    }

    setState(() => isSaving = true);
    try {
      if (title.isEmpty) {
        final metadata = await ScraperService.extractMetadata(url);
        if (metadata.success) {
          title = metadata.title;
          selectedPriority = metadata.suggestedPriority;
          extractedContent = metadata.content;
          if (noteController.text.trim().isEmpty) {
            noteController.text = metadata.description;
          }
          if (tagsController.text.trim().isEmpty) {
            tagsController.text = metadata.suggestedTags.join(', ');
          }
        } else {
          title = url;
        }
      }

      final exists = await database.linkExists(url);
      if (exists) {
        _showMessage('This link already exists');
        return;
      }

      await database.addLink(
        SavedLink(
          url: url,
          title: title,
          description: noteController.text.trim().isEmpty
              ? null
              : noteController.text.trim(),
          content: extractedContent,
          priority: selectedPriority,
          tags: tagsController.text.trim().isEmpty
              ? null
              : tagsController.text.trim(),
        ),
      );

      _showMessage('Link saved');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Save Link')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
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
                  const Icon(Icons.bookmark_add_outlined,
                      color: AppTheme.primaryColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Save links locally with a title, note, and priority.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                labelText: 'URL',
                hintText: 'https://example.com',
                prefixIcon: Icon(Icons.link),
              ),
              keyboardType: TextInputType.url,
            ),
            const SizedBox(height: 14),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Optional, filled from URL if blank',
                prefixIcon: Icon(Icons.title),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: noteController,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Why you saved it',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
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
                  child: Text(label.toUpperCase()),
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
                hintText: 'AI, Finance, Research',
                prefixIcon: Icon(Icons.local_offer_outlined),
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: isSaving ? null : saveLink,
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
                    : const Icon(Icons.check),
                label: const Text('Save Link'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
