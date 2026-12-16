import 'package:flutter/material.dart';

class Responsive {
  static bool isMobile(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 640;

  static bool isTablet(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    return w >= 640 && w < 1024;
  }

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 900;

  static bool isDesktop(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= 1024;

  static int kpiColumns(double width) {
    if (width >= 720) return 3;
    return 2;
  }

  static int productGridColumns(double width) {
    if (width >= 1100) return 4;
    if (width >= 740) return 3;
    return 2;
  }

  static int menuColumns(double width) {
    if (width >= 1024) return 3;
    if (width >= 640) return 2;
    return 1;
  }
}

class ResponsiveContainer extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ResponsiveContainer({
    super.key,
    required this.child,
    this.maxWidth = 1120,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
