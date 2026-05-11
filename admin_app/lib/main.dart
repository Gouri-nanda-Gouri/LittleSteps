import 'package:admin_app/dashboard.dart';
import 'package:admin_app/login.dart';
// Import other pages if you plan to navigate to them via named routes
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized(); // Recommended for Supabase init
  await Supabase.initialize(
     url: 'https://dkjwguigdecieyuyqbam.supabase.co',
 anonKey: 'sb_publishable_autioOyG_VQmUZyBNaIJlA_dkybWsyx',
  );
  runApp(const MainApp());
}

final supabase = Supabase.instance.client;

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Little Steps Admin',
      // The initial page that loads
      home: const Login(),

      // Define the routes here so Navigator.pushNamed works
      routes: {
        '/login': (context) => const Login(),
        '/dashboard': (context) => const Dashboard(),
      },
    );
  }
}
