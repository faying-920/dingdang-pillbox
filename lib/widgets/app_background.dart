import 'package:flutter/material.dart';

/// 全局统一页面背景：浅底 + 淡灰小动物线稿壁纸。
/// 卡片、表单字段保持白色实底浮在背景上，保证长辈可读。
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF7F4EE),
        image: DecorationImage(
          image: AssetImage('assets/images/bg_pattern.webp'),
          fit: BoxFit.cover,
          opacity: 0.85,
        ),
      ),
      child: child,
    );
  }
}
