/// 应用外部服务配置。
///
/// API Key 留空时，拍照识别会直接走兜底提示，不影响手动录入药品。
/// 联调时把百炼控制台获取的 Key 填入 [vlApiKey] 即可。
class AppConfig {
  AppConfig._();

  /// 阿里云百炼（DashScope）OpenAI 兼容接口地址（当前业务空间专属域名）
  static const String vlEndpoint =
      'https://ws-se42mn5en0u2osni.cn-beijing.maas.aliyuncs.com/compatible-mode/v1/chat/completions';

  /// 视觉理解模型名（阿里云百炼全模态模型，带新人免费额度）
  static const String vlModel = 'qwen3.5-omni-flash';

  /// 百炼 API Key：联调时填入，形如 sk-xxxxxxxx。
  /// 注意：提交 GitHub 前必须清空，不要把真实 Key 提交到仓库。
  static const String vlApiKey = '';

  /// 是否已经配置好视觉识别服务
  static bool get isVisionConfigured => vlApiKey.trim().isNotEmpty;
}
