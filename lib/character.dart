/// 应用吉祥物「小白」的角色设定与统一话术。
/// 所有页面涉及拟人化提示时，统一从这里取文案，保证口吻一致。
class Character {
  /// 吉祥物名字
  static const String name = '小白';

  /// 空药品列表提示
  static const String emptyMedicineTitle = '还没有记录药品';
  static const String emptyMedicineSubtitle = '小白陪你一起添加～';

  /// 到点服药提醒（拼接药名与剂量）
  static String remindMedicine(String medicineName, String dose) {
    final dosePart = dose.isEmpty ? '' : '，$dose';
    return '小白提醒你：该吃 $medicineName 了$dosePart';
  }

  /// 打卡成功反馈
  static const String takenSuccess = '真棒，这次服药已经记下啦';

  /// 漏服提醒
  static const String missedRemind = '这顿还没记录，记得补一下哦';

  /// 拍照识别结果待确认
  static const String recognizeResult = '小白认出了这盒药，你核对一下对不对';

  /// 识别进行中
  static const String recognizeProcessing = '小白正在辨认这盒药…';

  /// 识别入口按钮
  static const String recognizeCamera = '拍照识别';
  static const String recognizeAlbum = '相册选图';

  /// 识别结果缺药名
  static const String recognizeIncomplete = '认出的信息不完整，麻烦补充药名后再保存';

  /// 今日页：按时段问候
  static String greeting(int hour) {
    if (hour < 11) return '早上好';
    if (hour < 14) return '中午好';
    if (hour < 18) return '下午好';
    return '晚上好';
  }

  /// 今日页空状态
  static const String todayEmptyTitle = '今天还没有用药安排';
  static const String todayEmptySubtitle = '先去「药品」页添加一种药，并选好服用时段';

  /// 打卡按钮与已打卡标签
  static const String takenButton = '已服用';
  static const String takenLabel = '已打卡';

  /// 今日进度文案：今天已吃 x/y
  static String progress(int taken, int total) => '今天已吃 $taken / $total 次';

  /// 异常与兜底提示
  static const String loadFailed = '读取数据失败，请检查后重试';
  static const String retry = '重试';
  static const String saveFailed = '保存失败，请稍后再试';
  static const String deleteFailed = '删除失败，请稍后再试';
  static const String markFailed = '打卡失败，请稍后再试';
}
