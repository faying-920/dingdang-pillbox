import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';
import '../models/medicine.dart';

/// AI 解读失败时抛出，文案用于页面兜底提示。
class AdviceException implements Exception {
  final String message;
  AdviceException(this.message);

  @override
  String toString() => message;
}

/// AI 用药解读：基于本地已录入的药品信息，调用文本模型生成
/// 通俗的注意事项、禁忌与风险提醒，结果回落到本地保存。
///
/// 不做通用聊天：输入是当前药品档案，输出是针对性的用药提示。
class MedicineAdviceService {
  MedicineAdviceService._private();
  static final MedicineAdviceService instance =
      MedicineAdviceService._private();

  static const _systemPrompt =
      '你是一名面向老年人的用药护理助手，表达通俗、简短、稳妥，不夸大疗效。';

  String _buildUserPrompt(Medicine m) {
    final parts = <String>[
      '药品名称：${m.name}',
      if (m.genericName.isNotEmpty) '通用名：${m.genericName}',
      if (m.dosageForm.isNotEmpty) '剂型：${m.dosageForm}',
      if (m.spec.isNotEmpty) '规格：${m.spec}',
      if (m.dose.isNotEmpty) '单次剂量：${m.dose}',
      if (m.frequency.isNotEmpty) '用药频次：${m.frequency}',
      if (m.note.isNotEmpty) '医嘱备注：${m.note}',
    ];
    return '''请根据以下药品信息，给出给老年人看的用药提示：
${parts.join('\n')}

要求：
1. 用 3 条以内短句，分点说明服用要点、注意事项或需要警惕的情况；
2. 不要编造表单里没有的剂量、疗程和疗效；
3. 若信息不足以判断禁忌，就写通用提醒，不要臆测；
4. 结尾另起一行注明：以上仅供参考，具体请遵医嘱；
5. 只输出提示正文，不要称呼、不要前言后语。''';
  }

  /// 根据药品档案生成用药提示文本。失败时抛出 [AdviceException]。
  Future<String> generate(Medicine medicine) async {
    if (!AppConfig.isVisionConfigured) {
      throw AdviceException('AI 服务还没配置，可先手动填写备注');
    }
    if (medicine.name.trim().isEmpty) {
      throw AdviceException('请先填写药品名称，再生成用药提示');
    }

    final body = jsonEncode({
      'model': AppConfig.vlModel,
      'messages': [
        {'role': 'system', 'content': _systemPrompt},
        {'role': 'user', 'content': _buildUserPrompt(medicine)},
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
      throw AdviceException('网络不通或响应超时，用药提示生成失败');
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
      throw AdviceException('AI 服务返回异常（$detail），请稍后再试');
    }

    String content;
    try {
      final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
      final choices = decoded['choices'] as List<dynamic>;
      final message = choices.first['message'] as Map<String, dynamic>;
      content = message['content']?.toString().trim() ?? '';
    } catch (e) {
      throw AdviceException('没能读取到 AI 生成的用药提示');
    }

    if (content.isEmpty) {
      throw AdviceException('AI 没有返回有效内容，请稍后再试');
    }
    return content;
  }
}
