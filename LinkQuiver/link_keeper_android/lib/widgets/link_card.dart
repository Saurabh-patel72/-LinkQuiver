import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/link.dart';
import '../theme/app_theme.dart';

class LinkCard extends StatelessWidget {
  final SavedLink link;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onView;

  const LinkCard({
    super.key,
    required this.link,
    required this.onEdit,
    required this.onDelete,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final priorityColor = AppTheme.getPriorityColor(link.priorityString);
    final domain = _domainFromUrl(link.url);

    return Card(
      child: InkWell(
        onTap: onView,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildImagePreview(priorityColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                domain,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: AppTheme.primaryColor),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            _PriorityBadge(
                              label: link.priorityString,
                              color: priorityColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          link.title,
                          style: Theme.of(context).textTheme.headlineSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          link.description?.isNotEmpty == true
                              ? link.description!
                              : 'No note saved yet.',
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (link.tags?.isNotEmpty == true) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: link.getTags().take(4).map((tag) {
                    return Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        tag,
                        style: const TextStyle(
                          color: AppTheme.primaryColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      link.createdAt == null
                          ? link.url
                          : DateFormat.MMMd().format(link.createdAt!),
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  _ActionIcon(
                    tooltip: 'Open',
                    icon: Icons.open_in_new,
                    onPressed: () => _openLink(context),
                  ),
                  _ActionIcon(
                    tooltip: 'Share',
                    icon: Icons.ios_share,
                    onPressed: _shareLink,
                  ),
                  _ActionIcon(
                    tooltip: 'Edit',
                    icon: Icons.edit_outlined,
                    onPressed: onEdit,
                  ),
                  _ActionIcon(
                    tooltip: 'Delete',
                    icon: Icons.delete_outline,
                    onPressed: onDelete,
                    color: AppTheme.highPriority,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImagePreview(Color color) {
    final imageUrl = link.imageUrl;

    if (imageUrl != null && imageUrl.isNotEmpty) {
      if (imageUrl.startsWith('file://')) {
        final path = imageUrl.replaceFirst('file://', '');
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            File(path),
            width: 68,
            height: 68,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return _FallbackPreview(color: color);
            },
          ),
        );
      }

      if (imageUrl.startsWith('http://') || imageUrl.startsWith('https://')) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            imageUrl,
            width: 68,
            height: 68,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return _FallbackPreview(color: color);
            },
          ),
        );
      }
    }

    return _FallbackPreview(color: color);
  }

  String _domainFromUrl(String url) {
    try {
      final host = Uri.parse(url).host;
      return host.isEmpty ? url : host.replaceFirst('www.', '');
    } catch (_) {
      return url;
    }
  }

  Future<void> _openLink(BuildContext context) async {
    final normalizedUrl =
        link.url.contains('://') ? link.url : 'https://${link.url}';
    final uri = Uri.tryParse(normalizedUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      _showMessage(context, 'This link is not a valid URL');
      return;
    }

    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) {
        final fallbackOpened =
            await launchUrl(uri, mode: LaunchMode.platformDefault);
        if (!fallbackOpened && context.mounted) {
          _showMessage(context, 'No app found to open this link');
        }
      }
    } catch (e) {
      if (context.mounted) {
        _showMessage(context, 'Could not open link: $e');
      }
    }
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _shareLink() async {
    await Share.share(
      '${link.title}\n\n${link.description ?? ''}\n\n${link.url}',
      subject: link.title,
    );
  }
}

class _FallbackPreview extends StatelessWidget {
  final Color color;

  const _FallbackPreview({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Icon(Icons.bookmark_border, color: color, size: 30),
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  final String label;
  final Color color;

  const _PriorityBadge({
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? color;

  const _ActionIcon({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      visualDensity: VisualDensity.compact,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      color: color ?? AppTheme.subtextColor,
    );
  }
}
