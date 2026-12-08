import 'package:flutter/material.dart';

class AppBackIcon extends StatelessWidget {
  const AppBackIcon({super.key, this.color = purple});

  static const purple = Color(0xFF6B4EFF);

  final Color color;

  @override
  Widget build(BuildContext context) =>
      Icon(Icons.arrow_back_ios_new_rounded, size: 20, color: color);
}
