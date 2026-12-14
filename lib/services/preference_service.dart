import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 应用偏好设置（本地持久化，关闭应用后保留）。
///
/// 目前管理「大字老人模式」开关：开启后全局字号放大，方便长辈阅读。
class PreferenceService {
  PreferenceService._private();
  static final PreferenceService instance = PreferenceService._private();

  static const _keyLargeFont = 'large_font';

  /// 大字模式开关，界面通过监听它实时刷新。
  final ValueNotifier<bool> largeFont = ValueNotifier(false);

  /// 启动时读取已保存的偏好。
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    largeFont.value = prefs.getBool(_keyLargeFont) ?? false;
  }

  /// 切换并保存大字模式。
  Future<void> setLargeFont(bool value) async {
    largeFont.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyLargeFont, value);
  }

  /// 大字模式下的字号缩放比例。
  double get textScaleFactor => largeFont.value ? 1.3 : 1.0;
}
