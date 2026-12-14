import 'package:flutter_tts/flutter_tts.dart';

/// 端侧语音播报服务：把药名、剂量念给老人听。
///
/// 使用系统自带的语音合成（TTS），不上传音频、不依赖云端识别。
class TtsService {
  TtsService._private();
  static final TtsService instance = TtsService._private();

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    await _tts.setLanguage('zh-CN');
    await _tts.setSpeechRate(0.45);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    _ready = true;
  }

  /// 播报一段文字；设备没有中文语音包时静默失败，不影响打卡。
  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    try {
      await _ensureReady();
      await _tts.stop();
      await _tts.speak(text);
    } catch (_) {
      // 语音不可用就忽略，保留手动阅读方式
    }
  }

  /// 停止播报。
  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}
