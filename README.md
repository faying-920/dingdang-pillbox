# 叮当药匣（Dingdang Pillbox）

面向长辈的用药提醒 Android 应用，基于 **Flutter + SQLite(sqflite)** 开发。
吉祥物「小白」以拟人化话术提醒按时服药，帮助老人管理日常用药、记录打卡。

## 项目简介

家里老人容易忘记吃药、吃错次数。叮当药匣把药品档案、服药计划和每日打卡集中在一个页面：
录入药品后安排服用时段，今日页按时间顺序列出该吃的药，吃完一键打卡并记录依从情况。

## 已实现功能（第一轮迭代）

- **药品档案管理**：新增、编辑、删除、查询药品，数据存入本地数据库，关闭应用不丢失。
- **用药计划**：每种药可勾选 早上 / 中午 / 晚上 / 睡前 多个时段。
- **今日服药页**：按时段顺序列出今日待服药，显示小白提醒语；点「已服用」打卡，顶部显示今日进度（已吃 x/y）。
- **异常处理**：数据库读取、保存、打卡、删除失败时给出提示并保留页面；表单校验药品名称必填、时段必选、余量仅数字。
- **AI 拍照识别**：表单页支持拍照或从相册选图，调用多模态视觉模型识别药盒/药板，自动回填药名、通用名、剂型、规格、单次剂量、频次等；识别失败、网络不通或未配置 Key 时给出兜底提示，可手动填写。
- **统一界面**：浅色小动物线稿背景，小白形象与统一话术。

## 技术栈

- Flutter / Dart
- sqflite、path（本地 SQLite 数据库）
- image_picker（拍照 / 相册选图）、http（调用云端视觉模型）
- 阿里云百炼 Qwen-VL 视觉理解模型（识别药品信息，接口与 Key 在 `lib/config/app_config.dart` 配置）

## 数据库表（共 3 张）

| 表名 | 作用 | 主要字段 |
| --- | --- | --- |
| `medicines` | 药品档案 | id、name、generic_name、dosage_form、spec、dose、frequency、stock、expiry_date、note、created_at |
| `schedules` | 用药计划 | id、medicine_id、time_slot |
| `records` | 每日打卡记录 | id、medicine_id、time_slot、plan_date、taken_at、status |

## 目录结构

```
lib/
├── main.dart                  # 应用入口与主题
├── character.dart            # 小白角色设定与统一话术
├── config/app_config.dart     # 外部服务配置（视觉模型地址、模型名、API Key）
├── constants/time_slots.dart  # 服药时段常量（标签、默认时间、排序）
├── db/database.dart           # SQLite 单例与增删改查、升级迁移
├── models/                    # Medicine / Schedule / Record 数据模型
├── services/
│   └── medicine_recognition_service.dart # 视觉识别调用、JSON 解析与异常兜底
├── pages/
│   ├── main_shell.dart        # 底部导航框架
│   ├── medicine_list_page.dart# 药品列表
│   ├── medicine_edit_page.dart# 新增 / 编辑药品表单（含拍照识别入口）
│   └── today_page.dart        # 今日服药与打卡
└── widgets/app_background.dart# 全局背景组件
```

## 运行方式

```bash
flutter pub get
flutter run                 # 连接设备后运行
flutter build apk --release # 打包 release APK
```

## 后续迭代规划

- 语音录入药品
- 本地定时通知提醒
- 老人模式与语音播报
- 依从率统计页

## 识别服务配置说明

拍照识别依赖云端视觉模型。在 `lib/config/app_config.dart` 中填入百炼 API Key（`vlApiKey`）即可启用；留空时应用不会崩溃，识别按钮会提示先手动填写，不影响药品的手动录入与本地存储。
