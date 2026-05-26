import 'package:shared_preferences/shared_preferences.dart';

class AiConfig {
  final bool enabled;
  final String? modelPath;
  final bool autoEnrichOnSave;
  final bool allowModelToUpdatePriorityAndTags;
  final int threads;
  final int contextSize;
  final int? gpuLayers;

  const AiConfig({
    required this.enabled,
    required this.modelPath,
    required this.autoEnrichOnSave,
    required this.allowModelToUpdatePriorityAndTags,
    required this.threads,
    required this.contextSize,
    required this.gpuLayers,
  });

  bool get isReady =>
      enabled && modelPath != null && modelPath!.trim().isNotEmpty;

  AiConfig copyWith({
    bool? enabled,
    String? modelPath,
    bool? autoEnrichOnSave,
    bool? allowModelToUpdatePriorityAndTags,
    int? threads,
    int? contextSize,
    int? gpuLayers,
  }) {
    return AiConfig(
      enabled: enabled ?? this.enabled,
      modelPath: modelPath ?? this.modelPath,
      autoEnrichOnSave: autoEnrichOnSave ?? this.autoEnrichOnSave,
      allowModelToUpdatePriorityAndTags: allowModelToUpdatePriorityAndTags ??
          this.allowModelToUpdatePriorityAndTags,
      threads: threads ?? this.threads,
      contextSize: contextSize ?? this.contextSize,
      gpuLayers: gpuLayers ?? this.gpuLayers,
    );
  }
}

class AiPreferences {
  static const _kEnabled = 'ai_enabled';
  static const _kModelPath = 'ai_model_path';
  static const _kAutoEnrichOnSave = 'ai_auto_enrich_on_save';
  static const _kAllowUpdatePriorityAndTags = 'ai_allow_update_priority_tags';
  static const _kThreads = 'ai_threads';
  static const _kContextSize = 'ai_context_size';
  static const _kGpuLayers = 'ai_gpu_layers';

  Future<AiConfig> load() async {
    final prefs = await SharedPreferences.getInstance();
    return AiConfig(
      enabled: prefs.getBool(_kEnabled) ?? false,
      modelPath: prefs.getString(_kModelPath),
      autoEnrichOnSave: prefs.getBool(_kAutoEnrichOnSave) ?? true,
      allowModelToUpdatePriorityAndTags:
          prefs.getBool(_kAllowUpdatePriorityAndTags) ?? true,
      threads: prefs.getInt(_kThreads) ?? 4,
      contextSize: prefs.getInt(_kContextSize) ?? 2048,
      gpuLayers: prefs.getInt(_kGpuLayers),
    );
  }

  Future<void> save(AiConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kEnabled, config.enabled);
    if (config.modelPath == null) {
      await prefs.remove(_kModelPath);
    } else {
      await prefs.setString(_kModelPath, config.modelPath!);
    }
    await prefs.setBool(_kAutoEnrichOnSave, config.autoEnrichOnSave);
    await prefs.setBool(
      _kAllowUpdatePriorityAndTags,
      config.allowModelToUpdatePriorityAndTags,
    );
    await prefs.setInt(_kThreads, config.threads);
    await prefs.setInt(_kContextSize, config.contextSize);
    if (config.gpuLayers == null) {
      await prefs.remove(_kGpuLayers);
    } else {
      await prefs.setInt(_kGpuLayers, config.gpuLayers!);
    }
  }

  Future<void> clearModelPath() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kModelPath);
  }
}

