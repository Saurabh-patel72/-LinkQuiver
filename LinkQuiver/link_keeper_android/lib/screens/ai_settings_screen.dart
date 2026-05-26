import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:llama_flutter_android/llama_flutter_android.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/ai_preferences.dart';
import '../services/local_llm_service.dart';
import '../theme/app_theme.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  final _prefs = AiPreferences();
  final _llm = LocalLlmService.instance;

  AiConfig? _config;
  bool _busy = true;
  String? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _busy = true);
    try {
      final config = await _prefs.load();
      setState(() => _config = config);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save(AiConfig config) async {
    setState(() {
      _config = config;
      _status = null;
    });
    await _prefs.save(config);
  }

  Future<void> _pickAndImportModel() async {
    if (!Platform.isAndroid) {
      setState(() => _status = 'On-device AI is Android-only in this build.');
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Opening file picker...';
    });

    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['gguf'],
        withData: false,
        allowMultiple: false,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.single;
      final pickedPath = picked.path;
      if (pickedPath == null || pickedPath.trim().isEmpty) {
        setState(() => _status = 'Could not read the selected file path.');
        return;
      }

      final fileName = (picked.name.isNotEmpty ? picked.name : 'model.gguf')
          .trim();
      if (!fileName.toLowerCase().endsWith('.gguf')) {
        setState(() => _status = 'Please select a .gguf model file.');
        return;
      }

      setState(() => _status = 'Importing model into app storage...');

      final support = await getApplicationSupportDirectory();
      final modelsDir = Directory(p.join(support.path, 'models'));
      await modelsDir.create(recursive: true);

      final destPath = _uniquePath(modelsDir.path, fileName);
      await File(pickedPath).copy(destPath);

      final current = _config ?? (await _prefs.load());
      await _save(current.copyWith(enabled: true, modelPath: destPath));

      setState(() {
        _status = 'Model imported: ${p.basename(destPath)}';
      });
    } catch (e) {
      setState(() => _status = 'Failed to import model: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unloadModel() async {
    setState(() {
      _busy = true;
      _status = 'Unloading model...';
    });
    try {
      await _llm.unloadModel();
      setState(() => _status = 'Model unloaded.');
    } catch (e) {
      setState(() => _status = 'Failed to unload: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _testModel() async {
    final config = _config ?? await _prefs.load();
    if (!config.isReady) {
      setState(() => _status = 'Select a model file first.');
      return;
    }

    setState(() {
      _busy = true;
      _status = 'Running a quick test prompt...';
    });

    try {
      final output = await _llm.generateChat(
        config: config,
        template: 'chatml',
        messages: const [
          ChatMessage(
            role: 'system',
            content: 'Output only JSON.',
          ),
          ChatMessage(
            role: 'user',
            content: 'Return: {"ok":true,"model":"ready"}',
          ),
        ],
        maxTokens: 32,
        temperature: 0.0,
        topP: 0.9,
        topK: 40,
      );

      final cleaned = output.replaceAll('```', '').trim();
      setState(() => _status = 'Model replied: $cleaned');
    } catch (e) {
      setState(() => _status = 'Test failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;

    return Scaffold(
      appBar: AppBar(title: const Text('On-device AI')),
      body: _busy && config == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceTint,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.borderColor),
                  ),
                  child: const Text(
                    'Run Qwen/GGUF models fully offline on your phone for summaries, tags, and priority.',
                  ),
                ),
                const SizedBox(height: 14),
                SwitchListTile(
                  title: const Text('Enable on-device AI'),
                  subtitle: Text(
                    (config?.modelPath?.isNotEmpty == true)
                        ? 'Model selected'
                        : 'Select a GGUF model first',
                  ),
                  value: config?.enabled ?? false,
                  onChanged: _busy || config == null
                      ? null
                      : (value) => _save(config.copyWith(enabled: value)),
                ),
                SwitchListTile(
                  title: const Text('Auto-enrich new links'),
                  subtitle: const Text(
                    'Generate AI summary, tags and priority after saving.',
                  ),
                  value: config?.autoEnrichOnSave ?? true,
                  onChanged: _busy || config == null
                      ? null
                      : (value) =>
                          _save(config.copyWith(autoEnrichOnSave: value)),
                ),
                SwitchListTile(
                  title: const Text('Allow AI to update tags/priority'),
                  subtitle: const Text(
                    'When enabled, AI can overwrite the suggested tags and importance.',
                  ),
                  value: config?.allowModelToUpdatePriorityAndTags ?? true,
                  onChanged: _busy || config == null
                      ? null
                      : (value) => _save(
                            config.copyWith(
                              allowModelToUpdatePriorityAndTags: value,
                            ),
                          ),
                ),
                const SizedBox(height: 6),
                ListTile(
                  title: const Text('Model file'),
                  subtitle: Text(
                    config?.modelPath?.isNotEmpty == true
                        ? config!.modelPath!
                        : 'Not selected',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.folder_open),
                  onTap: _busy ? null : _pickAndImportModel,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _busy ? null : _unloadModel,
                        icon: const Icon(Icons.stop_circle_outlined),
                        label: const Text('Unload'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _busy ? null : _testModel,
                        icon: const Icon(Icons.bolt_outlined),
                        label: const Text('Test'),
                      ),
                    ),
                  ],
                ),
                if (_status != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: Text(
                      _status!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  static String _uniquePath(String dir, String fileName) {
    var candidate = p.join(dir, fileName);
    if (!File(candidate).existsSync()) return candidate;

    final base = p.basenameWithoutExtension(fileName);
    final ext = p.extension(fileName);
    var i = 1;
    while (File(candidate).existsSync()) {
      candidate = p.join(dir, '$base ($i)$ext');
      i++;
    }
    return candidate;
  }
}
