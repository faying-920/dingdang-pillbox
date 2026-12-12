/// 服药时段常量：key、中文名、默认时间与排序顺序。
/// 后续本地通知（D7）按默认时间触发。
class TimeSlots {
  static const String morning = 'morning';
  static const String noon = 'noon';
  static const String evening = 'evening';
  static const String bedtime = 'bedtime';

  /// 全部时段，按一天中的先后顺序排列
  static const List<String> all = [morning, noon, evening, bedtime];

  /// 时段 key → 中文名
  static const Map<String, String> labels = {
    morning: '早上',
    noon: '中午',
    evening: '晚上',
    bedtime: '睡前',
  };

  /// 时段 key → 默认建议时间
  static const Map<String, String> defaultTimes = {
    morning: '08:00',
    noon: '12:00',
    evening: '18:00',
    bedtime: '21:00',
  };

  static String labelOf(String slot) => labels[slot] ?? slot;
  static String timeOf(String slot) => defaultTimes[slot] ?? '';

  /// 时段在一天中的先后序号，用于排序
  static int orderOf(String slot) => all.indexOf(slot);
}
