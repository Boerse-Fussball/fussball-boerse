import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'screens/home_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
  runApp(const FussballBoerseApp());
}

class FussballBoerseApp extends StatelessWidget {
  const FussballBoerseApp({super.key});

  @override
  Widget build(BuildContext context) {
    const green = Color(0xFF087A45);
    return MaterialApp(
      title: 'Fußball-Börse Deutschland',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: green),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7F6),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: Color(0xFF17231D)),
      ),
      home: const HomeShell(),
    );
  }
}
