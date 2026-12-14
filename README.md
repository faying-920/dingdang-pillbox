# 叮当药匣（Dingdang Pillbox）

面向长辈的用药提醒 Android 应用，基于 **Flutter + SQLite(sqflite)** 开发。
吉祥物「小白」以拟人化话术提醒按时服药，帮助老人管理日常用药、记录打卡与依从情况。

## 项目简介

家里老人容易忘记吃药、吃错次数。叮当药匣把药品档案、服药计划、每日打卡和依从统计集中在一个应用里：
录入药品后安排服用时段，今日页按时间顺序列出该吃的药，到点推送本地通知并可语音播报，吃完一键打卡；
统计页汇总近 7 天依从率，并由 AI 生成服药小结。

## 已实现功能

### 基础用药管理
- **药品档案管理**：新增、编辑、删除、查询药品，数据存入本地数据库，关闭应用不丢失。
- **用药计划**：每种药可勾选 早上 / 中午 / 晚上 / 睡前 多个时段。
- **今日服药页**：按时段顺序列出今日待服药，显示小白提醒语；点「已服用」打卡，顶部显示今日进度（已吃 x/y）。
- **依从率统计页**：汇总近 7 天应服 / 已服 / 漏服次数与依从率进度条。
- **示例数据**：首次安装自动写入两条示例药品（维生素C片、布洛芬缓释胶囊），便于查看今日安排与统计效果，可自行删除。

### AI 能力（结果均落库保存，非通用聊天框）
- **AI 拍照识别**：表单页支持拍照或从相册选图，调用多模态视觉模型识别药盒/药板，自动回填药名、通用名、剂型、规格、单次剂量、频次等。
- **AI 用药解读**：药品保存后，基于本地录入字段生成注意事项 / 禁忌 / 风险提醒，结尾附「仅供参考，遵医嘱」，存入药品档案。
- **AI 服药小结**：统计页基于近 7 天打卡记录（应服、已服、漏服、依从率、药名清单）生成复盘建议。

### 提醒与适老化
- **本地通知提醒**：按各时段默认时间（早 08:00 / 午 12:00 / 晚 18:00 / 睡前 21:00）每日重复推送；保存药品后重建通知，删除药品时取消对应通知。
- **TTS 语音播报**：今日页每条卡片可点喇叭端侧播报药名与剂量，不上传音频。
- **大字老人模式**：三页右上角可切换大字模式（全局字号放大 1.3 倍），开关本地持久化，重启应用后保持。

### 异常处理
- 数据库读取、保存、打卡、删除、通知调度失败时给出提示并保留页面，不白屏崩溃。
- 表单校验：药品名称必填、服用时段至少选一个、剩余数量仅数字。
- AI / 识别服务网络不通、超时或未配置 Key 时走兜底提示，可继续手动录入；通知与播报失败静默降级，不阻断主流程。

## 技术栈

- Flutter / Dart
- sqflite、path（本地 SQLite 数据库）
- image_picker（拍照 / 相册选图）、http（调用云端模型）
- flutter_local_notifications + timezone（本地定时通知）
- flutter_tts（端侧中文语音播报）
- shared_preferences（大字模式偏好持久化）
- 阿里云百炼 qwen3.5-omni-flash 多模态 / 文本模型（识别药品、生成用药解读与服药小结）

## 数据库表（共 3 张）

| 表名 | 作用 | 主要字段 |
| --- | --- | --- |
| `medicines` | 药品档案 | id、name、generic_name、dosage_form、spec、dose、frequency、stock、expiry_date、note、advice（AI 用药提示）、created_at |
| `schedules` | 用药计划 | id、medicine_id、time_slot |
| `records` | 每日打卡记录 | id、medicine_id、time_slot、plan_date、taken_at、status |

## 目录结构

```
lib/
├── main.dart                  # 应用入口、主题、全局字号注入
├── character.dart             # 小白角色设定与统一话术
├── config/app_config.dart     # 外部服务配置（模型地址、模型名、API Key 占位）
├── constants/time_slots.dart  # 服药时段常量（标签、默认时间、排序）
├── db/database.dart           # SQLite 单例、增删改查、版本升级迁移、示例种子
├── models/                    # Medicine / Schedule / Record 数据模型
├── services/
│   ├── medicine_recognition_service.dart # 视觉识别调用、JSON 解析与异常兜底
│   ├── medicine_advice_service.dart      # AI 用药解读（注意事项/禁忌/风险）
│   ├── adherence_summary_service.dart    # AI 服药小结（依从率复盘建议）
│   ├── notification_service.dart         # 本地定时通知调度与取消
│   ├── tts_service.dart                   # 端侧语音播报
│   └── preference_service.dart           # 大字模式偏好持久化
├── pages/
│   ├── main_shell.dart         # 底部导航框架（今日 / 药品 / 统计）
│   ├── medicine_list_page.dart # 药品列表、新增、编辑、删除
│   ├── medicine_edit_page.dart # 新增 / 编辑表单（拍照识别、AI 用药提示）
│   ├── today_page.dart         # 今日服药、打卡、语音播报
│   └── stats_page.dart         # 依从率统计与 AI 服药小结
└── widgets/app_background.dart # 全局背景组件
```

## 运行方式

```bash
flutter pub get
flutter run                  # 连接设备后运行
flutter build apk --release  # 打包 release APK
```

## AI 服务配置说明

拍照识别、AI 用药解读、AI 服药小结均依赖云端大模型。配置方法：

1. 在阿里云百炼控制台开通模型并获取 API Key；
2. 打开 `lib/config/app_config.dart`，把 Key 填入 `vlApiKey`（形如 `sk-xxxxxxxx`）；
3. 留空时应用不会崩溃，AI 相关入口会提示稍后再试或手动填写，不影响手动录入与本地存储。

> 安全提醒：仓库中 `vlApiKey` 保持为空占位，**不要把真实 Key 提交到 GitHub**；对外交付前请确认配置文件中无真实密钥。

## 迭代记录

- 第一轮：药品档案增删改查、用药计划、今日打卡、异常处理。
- 第二轮：本地通知提醒、TTS 语音播报、大字老人模式、AI 用药解读、依从统计页。
- 第三轮：界面细节打磨、示例药品数据、README 与目录结构完善。
