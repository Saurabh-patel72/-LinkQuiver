import 'package:flutter/material.dart';
import '../models/link.dart';
import '../theme/app_theme.dart';

class LinkForm extends StatefulWidget {
  final SavedLink? initialLink;
  final Function(String url, String title, Priority priority, String tags)
      onSubmit;
  final Function(String description) onMetadataFetched;
  final bool isLoading;

  const LinkForm({
    super.key,
    this.initialLink,
    required this.onSubmit,
    required this.onMetadataFetched,
    this.isLoading = false,
  });

  @override
  State<LinkForm> createState() => _LinkFormState();
}

class _LinkFormState extends State<LinkForm> {
  late TextEditingController urlController;
  late TextEditingController titleController;
  late TextEditingController tagsController;
  late Priority selectedPriority;

  @override
  void initState() {
    super.initState();
    urlController = TextEditingController(text: widget.initialLink?.url ?? '');
    titleController =
        TextEditingController(text: widget.initialLink?.title ?? '');
    tagsController =
        TextEditingController(text: widget.initialLink?.tags ?? '');
    selectedPriority = widget.initialLink?.priority ?? Priority.medium;
  }

  @override
  void dispose() {
    urlController.dispose();
    titleController.dispose();
    tagsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // URL Input
        TextField(
          controller: urlController,
          decoration: InputDecoration(
            labelText: 'URL',
            hintText: 'https://example.com',
            prefixIcon: const Icon(Icons.link),
            enabled: !widget.isLoading,
          ),
          keyboardType: TextInputType.url,
        ),
        const SizedBox(height: 16),

        // Title Input
        TextField(
          controller: titleController,
          decoration: InputDecoration(
            labelText: 'Title',
            hintText: 'Link title',
            prefixIcon: const Icon(Icons.title),
            enabled: !widget.isLoading,
          ),
        ),
        const SizedBox(height: 16),

        // Priority Dropdown
        DropdownButtonFormField<Priority>(
          initialValue: selectedPriority,
          decoration: InputDecoration(
            labelText: 'Priority',
            prefixIcon: const Icon(Icons.flag),
            enabled: !widget.isLoading,
          ),
          items: Priority.values.map((priority) {
            return DropdownMenuItem(
              value: priority,
              child: Text(
                priority.toString().split('.').last.toUpperCase(),
                style: TextStyle(
                  color: AppTheme.getPriorityColor(
                    priority.toString().split('.').last,
                  ),
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }).toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() => selectedPriority = value);
            }
          },
        ),
        const SizedBox(height: 16),

        // Tags Input
        TextField(
          controller: tagsController,
          decoration: InputDecoration(
            labelText: 'Tags',
            hintText: 'linkedin, article, ai',
            prefixIcon: const Icon(Icons.local_offer),
            enabled: !widget.isLoading,
          ),
        ),
        const SizedBox(height: 24),

        // Submit Button
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: widget.isLoading ? null : _handleSubmit,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: widget.isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text('Save Link'),
            ),
          ),
        ),
      ],
    );
  }

  void _handleSubmit() {
    final url = urlController.text.trim();
    final title = titleController.text.trim();
    final tags = tagsController.text.trim();

    if (url.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a URL')),
      );
      return;
    }

    widget.onSubmit(url, title, selectedPriority, tags);
  }
}
