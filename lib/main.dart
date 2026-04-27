import 'package:flutter/material.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app_theme.dart';
import 'data/database_service.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es_BO');
  await DatabaseService.instance.database;

  runApp(const BaleManagerApp());
}

class BaleManagerApp extends StatelessWidget {
  const BaleManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Fardillos',
      theme: AppTheme.buildTheme(),
      home: const HomeScreen(),
    );
  }
}
