import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// 识别出的药品信息（对应表单字段，未识别到的字段留空）
class RecognizedMedicine {
  final String name;
  final String genericName;
  final String dosageForm;
  final String spec;
  final String dose;
  final String frequency;
  final String note;

  const RecognizedMedicine({
    this.name = '',
    this.genericName = '',
    this.dosageForm = '',
    this.spec = '',
    this.dose = '',
    this.frequency = '',
    this.note = '',
  });

  factory RecognizedMedicine.fromJson(Map<String, dynamic> json) {
    String str(Object? v) => (v == null) ? '' : v.toString().trim();
    return RecognizedMedicine(
      name: str(json['name']),
      genericName: str(json['genericName']),
      dosageForm: str(json['dosageForm']),
      spec: str(json['spec']),
      dose: str(json['dose']),
      frequency: str(json['frequency']),
      note: str(json['note']),
    );
  }

  /// 是否至少认出了药品名称
  bool get hasName => name.isNotEmpty;
}

/// 识别过程中的可预期异常，文案用于页面兜底提示
class RecognitionException implements Exception {
  final String message;
  RecognitionException(this.message);

  @override
  String toString() => message;
}

/// 拍照识别药品：调用多模态视觉模型，把药盒/药板照片转成结构化药品信息。
class MedicineRecognitionService {
  MedicineRecognitionService._private();
  static final MedicineRecognitionService instance =
      MedicineRecognitionService._private();

  static const _systemPrompt = '你是一名严谨的药品信息识别助手。';

  static const _userPrompt = '''
请观察这张药盒、药板或药品说明书照片，提取药品信息。
只返回一个 JSON 对象，不要任何多余解释，不要 Markdown 代码块。
字段如下：
- name：药品商品名；没有商品名就填通用名
- genericName：药品通用名
- dosageForm：剂型，只能从「片剂、胶囊、颗粒、口服液、丸剂、软膏、其他」中选一个
- spec：规格，如 0.3g、0.25g*24粒
- dose：单次剂量，如 1片、5ml
- frequency：用药频次，只能从「每日1次、每日2次、每日3次、每日4次、隔日1次、遵医嘱」中选一个，判断不了就留空
- note：用法或注意事项，如饭后服用；没有就留空
照片里看不清的字段一律返回空字符串。
如果照片里根本没有药品（比如风景、人脸、杂物），直接返回 {}。''';

  /// 传入图片字节，返回识别结果。失败时抛出 [RecognitionException]。
  Future<RecognizedMedicine> recognize(Uint8List imageBytes) async {
    if (!AppConfig.isVisionConfigured) {
      throw RecognitionException('识别服务还没配置，请先手动填写药品信息');
    }

    final base64Image = base64Encode(imageBytes);
    final body = jsonEncode({
      'model': AppConfig.vlModel,
      'messages': [
        {'role': 'system', 'content': _systemPrompt},
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': _userPrompt},
            {
              'type': 'image_url',
              'image_url': {
                'url': 'data:image/jpeg;base64,$base64Image',
              },
            },
          ],
        },
      ],
      'temperature': 0.1,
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
      throw RecognitionException('网络不通或响应超时，识别失败，可手动填写');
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
      throw RecognitionException('识别服务返回异常（$detail），请稍后再试');
    }

    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    } catch (e) {
      throw RecognitionException('识别结果解析失败，请手动填写');
    }

    String content;
    try {
      final choices = decoded['choices'] as List<dynamic>;
      final message = choices.first['message'] as Map<String, dynamic>;
      content = message['content']?.toString() ?? '';
    } catch (e) {
      throw RecognitionException('没能从识别结果中读到药品信息');
    }

    final json = _extractJsonObject(content);
    if (json == null) {
      throw RecognitionException('没认出这盒药，请换一张清晰的照片，或手动填写');
    }

    final recognized = RecognizedMedicine.fromJson(json);
    // 模型对非药品图片常返回字段全空的 JSON，这种情况不能当成功处理
    if (!recognized.hasName) {
      throw RecognitionException('没认出这盒药，请换一张清晰的照片，或手动填写');
    }
    return recognized;
  }

  /// 模型有时会用 ```json 包裹或夹带说明，这里截取第一个 { 到最后一个 }。
  Map<String, dynamic>? _extractJsonObject(String content) {
    if (content.isEmpty) return null;
    final start = content.indexOf('{');
    final end = content.lastIndexOf('}');
    if (start < 0 || end <= start) return null;
    final slice = content.substring(start, end + 1);
    try {
      return jsonDecode(slice) as Map<String, dynamic>;
    } catch (e) {
      return null;
    }
  }
}
