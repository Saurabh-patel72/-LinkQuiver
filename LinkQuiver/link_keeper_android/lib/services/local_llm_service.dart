import 'dart:async';
import 'dart:io';

import 'package:llama_flutter_android/llama_flutter_android.dart';

import 'ai_preferences.dart';

class LocalLlmService {
  LocalLlmService._();

  static final LocalLlmService instance = LocalLlmService._();

  final AiPreferences _preferences = AiPreferences();

  LlamaController _controller = LlamaController();
  String? _loadedModelPath;
  Future<void>? _loadFuture;

  Stream<double> get loadProgress => _controller.loadProgress;

  Future<AiConfig> loadConfig() => _preferences.load();

  Future<void> saveConfig(AiConfig config) => _preferences.save(config);

  bool get isAndroid => Platform.isAndroid;

  Future<bool> isModelLoaded() => _controller.isModelLoaded();

  Future<void> _resetController({required bool resetLoadFuture}) async {
    try {
      await _controller.dispose();
    } finally {
      _controller = LlamaController();
      _loadedModelPath = null;
      if (resetLoadFuture) _loadFuture = null;
    }
  }

  Future<void> unloadModel() async {
    await _resetController(resetLoadFuture: true);
  }

  Future<void> ensureModelLoaded(AiConfig config) async {
    if (!Platform.isAndroid) {
      throw UnsupportedError('On-device AI is Android-only in this build.');
    }
    if (!config.isReady) {
      throw StateError('AI is not configured. Set a GGUF model path first.');
    }

    final modelPath = config.modelPath!.trim();
    if (!File(modelPath).existsSync()) {
      throw StateError('Model file not found at: $modelPath');
    }

    final alreadyLoaded = await _controller.isModelLoaded();
    if (alreadyLoaded && _loadedModelPath == modelPath) return;

    if (_loadFuture != null) return _loadFuture!;

    _loadFuture = () async {
      if (alreadyLoaded) {
        await _resetController(resetLoadFuture: false);
      }

      final gpu = await _controller.detectGpu();
      final resolvedGpuLayers = config.gpuLayers ?? gpu.recommendedGpuLayers;

      await _controller.loadModel(
        modelPath: modelPath,
        threads: config.threads,
        contextSize: config.contextSize,
        gpuLayers: resolvedGpuLayers,
      );
      _loadedModelPath = modelPath;
    }();

    try {
      await _loadFuture;
    } finally {
      _loadFuture = null;
    }
  }

  Future<String> generateChat({
    required AiConfig config,
    required List<ChatMessage> messages,
    String? template,
    int maxTokens = 320,
    double temperature = 0.2,
    double topP = 0.9,
    int topK = 40,
    double repeatPenalty = 1.1,
  }) async {
    await ensureModelLoaded(config);

    final buffer = StringBuffer();
    await for (final token in _controller.generateChat(
      messages: messages,
      template: template,
      maxTokens: maxTokens,
      temperature: temperature,
      topP: topP,
      topK: topK,
      repeatPenalty: repeatPenalty,
    )) {
      buffer.write(token);
    }
    return buffer.toString();
  }

  Future<GpuInfo> detectGpu() => _controller.detectGpu();
}
