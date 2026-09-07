import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'utils/perf.dart';
import 'screens/login_screen.dart';
import 'package:provider/provider.dart';
import 'providers/user_provider.dart';
import 'package:firebase_core/firebase_core.dart';

void main() async {
  // Program starts
  WidgetsFlutterBinding.ensureInitialized();
  Perf.start();
  // Firebase must be ready before LoginScreen requests anonymous auth. This is
  // independent from bird loading, which remains lazy and does not delay boot.
  try {
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: "AIzaSyB8hKUX_vxJ4o3pNPAudwjtJY_tKgj0ifM",
        authDomain: "chirp-60b12.firebaseapp.com",
        projectId: "chirp-60b12",
        storageBucket: "chirp-60b12.firebasestorage.app",
        messagingSenderId: "1029341009830",
        appId: "1:1029341009830:web:41520b1210e51efb9ce167",
      ),
    );
    debugPrint("Firebase initialized: ${Firebase.app().name}");
  } catch (error) {
    debugPrint('Firebase init error: $error');
  }

  // Start the app immediately. Bird data will be loaded in background to avoid
  // delaying first render and user interaction.
  runApp(
    MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => UserProvider())],
      child: const ChirpApp(),
    ), // Provider that allows holding logged in user
  );

  // NOTE: We no longer start a full background load automatically. Screens
  // will request pages on-demand (lazy pagination) to avoid hammering the
  // backend and to improve startup performance.

  // Log time-to-first-frame (approx). Uses the scheduler to detect first frame.
  try {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      debugPrint('Time to first frame: ${Perf.elapsedMs()} ms');
    });
  } catch (_) {}
}

class ChirpApp extends StatelessWidget {
  const ChirpApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      showPerformanceOverlay: false,
      title: 'Chirp',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green, // any Color
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      home: LoginScreen(), //First screen the user sees
    );
  }
}
