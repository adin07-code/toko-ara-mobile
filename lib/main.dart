import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/store_provider.dart';
import 'screens/home_shell.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TokoAraApp());
}

class TokoAraApp extends StatelessWidget {
  const TokoAraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => StoreProvider()..init(),
      child: MaterialApp(
        title: 'Toko Ara POS - Griya Sarana Informatika',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const HomeShell(),
      ),
    );
  }
}
