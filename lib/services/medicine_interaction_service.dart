import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/medicine.dart';

/// AI 搭配检查失败时抛出，文案用于页面兜底提示。
class InteractionException implements Exception {
  final String message;
  InteractionException(this.message);

  @override
  String toString() => message;
}

/// AI 多药搭配 / 禁忌检查：把本地已录入的多种药品汇总发给文本模型，
/// 分析是否存在重复成分、同类叠加、相互作用或同服风险，并给出稳妥建议。
///
/// 不做通用聊天：输入是当前药箱里的药品档案，输出是针对性的搭配提醒。
class MedicineInteractionService {
  MedicineInteractionService._private();
  static final MedicineInteractionService instance =
      MedicineInteractionService._private();

  static const _systemPrompt =
      '你是一名面向老年人的用药护理助手，表达通俗、简短、稳妥，不夸大疗效，不替代医生诊断。';

  String _buildUserPrompt(List<Medicine> medicines) {
    final lines = <String>[];
    for (var i = 0; i < medicines.length; i++) {
      final m = medicines[i];
      final parts = <String>[
        '药品名称：${m.name}',
        if (m.genericName.isNotEmpty) '通用名：${m.genericName}',
        if (m.spec.isNotEmpty) '规格：${m.spec}',
        if (m.dose.isNotEmpty) '单次剂量：${m.dose}',
        if (m.frequency.isNotEmpty) '用药频次：${m.frequency}',
        if (m.note.isNotEmpty) '医嘱备注：${m.note}',
      ];
      lines.add('${i + 1}. ${parts.join('；')}');
    }

    return '''以下是当前药箱中在服的药品：
${lines.join('\n')}

请从老年人用药安全角度检查：
1. 是否存在重复成分、同类药物叠加或可能过量的情况；
2. 这些药之间是否有需要警惕的相互作用或同服风险；
3. 是否需要错开时间服用，给出稳妥的服用安排建议；
4. 若信息不足以判断，就写通用提醒，不要臆测成分、剂量和疗效；
5. 用分点短句输出，3 到 6 条以内；
6. 结尾另起一行注明：以上仅供参考，具体请遵医嘱；
7. 只输出检查结果正文，不要称呼、不要前言后语。''';
  }

  /// 汇总药箱内药品做搭配检查。失败时抛出 [InteractionException]。
  Future<String> check(List<Medicine> medicines) async {
    if (!AppConfig.isVisionConfigured) {
      throw InteractionException('AI 服务还没配置，可先手动核对药品禁忌');
    }

    final valid = medicines
        .where((m) => m.name.trim().isNotEmpty)
        .toList();
    if (valid.length < 2) {
      throw InteractionException('至少录入两种药，才能做多药搭配检查');
    }

    final body = jsonEncode({
      'model': AppConfig.vlModel,
      'messages': [
        {'role': 'system', 'content': _systemPrompt},
        {'role': 'user', 'content': _buildUserPrompt(valid)},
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
      throw InteractionException('网络不通或响应超时，搭配检查失败');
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
      throw InteractionException('AI 服务返回异常（$detail），请稍后再试');
    }

    String content;
    try {
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>;
      final message = choices.first['message'] as Map<String, dynamic>;
      content = message['content']?.toString().trim() ?? '';
    } catch (e) {
      throw InteractionException('没能读取到 AI 生成的检查结果');
    }

    if (content.isEmpty) {
      throw InteractionException('AI 没有返回有效内容，请稍后再试');
    }
    return content;
  }
}
