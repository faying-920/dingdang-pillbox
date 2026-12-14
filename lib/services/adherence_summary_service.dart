import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// 小结生成失败时抛出，文案用于页面兜底提示。
class SummaryException implements Exception {
  final String message;
  SummaryException(this.message);

  @override
  String toString() => message;
}

/// AI 服药小结：基于本地打卡统计（应服/已服/漏服/依从率）生成
/// 复盘小结、漏服提醒与改进建议。输入是本地真实数据，不做通用聊天。
class AdherenceSummaryService {
  AdherenceSummaryService._private();
  static final AdherenceSummaryService instance =
      AdherenceSummaryService._private();

  static const _systemPrompt =
      '你是一名耐心的老年人用药护理助手，语气鼓励、通俗、简短，不说教。';

  /// 根据近 7 天打卡统计生成一段服药小结。
  Future<String> generate({
    required int expected,
    required int taken,
    required int missed,
    required double rate,
    required List<String> medicineNames,
  }) async {
    if (!AppConfig.isVisionConfigured) {
      throw SummaryException('AI 服务还没配置，可先查看上面的统计数据');
    }
    if (expected <= 0) {
      throw SummaryException('还没有用药安排，先添加药品后再生成小结');
    }

    final percent = (rate * 100).toStringAsFixed(0);
    final medPart =
        medicineNames.isEmpty ? '暂无具体药品名称' : medicineNames.join('、');
    final userPrompt = '''根据以下近 7 天的本地服药打卡数据，给一段用药复盘小结：
- 应服次数：$expected
- 已服次数：$taken
- 漏服次数：$missed
- 依从率：$percent%
- 涉及药品：$medPart

要求：
1. 用 3 条以内短句，先肯定做得好的地方，再点出漏服情况，最后给一条可行的改进建议；
2. 依从率低于 60% 时温和提醒按时服药；高于 90% 时给予鼓励；
3. 不要编造数据，不要开药方；
4. 结尾另起一行注明：以上仅供参考，具体请遵医嘱；
5. 只输出小结正文。''';

    final body = jsonEncode({
      'model': AppConfig.vlModel,
      'messages': [
        {'role': 'system', 'content': _systemPrompt},
        {'role': 'user', 'content': userPrompt},
      ],
      'temperature': 0.3,
    });

    final client = http.Client();
    http.Response resp;
    try {
      resp = await client
          .post(
            Uri.parse(AppConfig.vlEndpoint),
            headers: {
              'Authorization': 'Bearer ${AppConfig.vlApiKey}',
              'Content-Type': 'application/json',
            },
            body: body,
          )
          .timeout(const Duration(seconds: 30));
    } catch (e) {
      throw SummaryException('网络不通或响应超时，小结生成失败');
    } finally {
      client.close();
    }

    if (resp.statusCode != 200) {
      String detail = '${resp.statusCode}';
      try {
        final err = jsonDecode(resp.body) as Map<String, dynamic>;
        final code = err['code'] ?? err['error']?['code'];
        final msg = err['message'] ?? err['error']?['message'];
        if (code != null) detail += ' $code';
        if (msg != null) {
          final m = msg.toString();
          detail += ' ${m.length > 80 ? m.substring(0, 80) : m}';
        }
      } catch (_) {}
      throw SummaryException('AI 服务返回异常（$detail），请稍后再试');
    }

    String content;
    try {
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>;
      final message = choices.first['message'] as Map<String, dynamic>;
      content = message['content']?.toString().trim() ?? '';
    } catch (e) {
      throw SummaryException('没能读取到 AI 生成的小结');
    }

    if (content.isEmpty) {
      throw SummaryException('AI 没有返回有效内容，请稍后再试');
    }
    return content;
  }
}
