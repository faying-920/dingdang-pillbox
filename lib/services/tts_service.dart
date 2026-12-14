import 'package:flutter_tts/flutter_tts.dart';
import 'package:android_intent_plus/android_intent.dart';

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
    // 语速放慢，方便长辈听清；音调略调高，听感更明快亲昵（小白人设）。
    await _tts.setSpeechRate(0.4);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.15);
    _ready = true;
  }

  /// 检查本机是否可用中文语音合成。
  ///
  /// 没有安装 TTS 引擎、或缺少中文语音数据时返回 false，
  /// 由页面给出提示并引导去系统设置下载语音包。
  Future<bool> isChineseAvailable() async {
    try {
      await _ensureReady();
      final result = await _tts.isLanguageAvailable('zh-CN');
      // FlutterTts 返回：1 可用；其余为不可用 / 缺数据 / 缺引擎。
      return result == 1;
    } catch (_) {
      return false;
    }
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

  /// 打开系统「文字转语音（TTS）」设置页，引导用户安装 / 下载中文语音包。
  ///
  /// App 不能自动安装引擎或语音数据，只能跳转到设置页由用户本人操作。
  Future<void> openTtsSettings() async {
    try {
      final intent = AndroidIntent(
        action: 'android.settings.TTS_SETTINGS',
      );
      await intent.launch();
    } catch (_) {}
  }
}
