import 'package:flutter/services.dart';

void registerBackHandler(void Function() onBack) {}

void ensureGuard() {}

Future<void> exitApp() async {
  await SystemNavigator.pop();
}
