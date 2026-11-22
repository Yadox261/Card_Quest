import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:card_quest/providers/auth_provider.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/screens/login_screen.dart';
import 'package:card_quest/screens/progress_ranking_screen.dart';
import 'firebase_options.dart';

/// Instancia global de Firestore para usar en toda la app
final FirebaseFirestore db = FirebaseFirestore.instance;

/// Mientras sea true, la compuerta mantiene la pantalla de login
/// visible para permitir que la animación de Rive concluya.
final ValueNotifier<bool> holdLogin = ValueNotifier(false);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  debugPrint('✅ Firebase conectado: ${Firebase.app().options.projectId}');

  // Proveedores globales con MultiProvider (Clean Architecture con Provider)
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => BattleProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Card Quest',
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0F0E17),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFD210EB),
          brightness: Brightness.dark,
        ),
      ),
      home: const AuthGate(),
    );
  }
}

/// Compuerta de autenticación que reacciona en tiempo real a los cambios
/// de AuthProvider y al estado de retención de animación (holdLogin).
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();

    return ValueListenableBuilder<bool>(
      valueListenable: holdLogin,
      builder: (context, hold, _) {
        // Estado inicial mientras Firebase comprueba el token
        if (authProvider.status == AuthStatus.uninitialized) {
          return const Scaffold(
            backgroundColor: Color(0xFF0F0E17),
            body: Center(
              child: CircularProgressIndicator(color: Color(0xFFD210EB)),
            ),
          );
        }

        // Si el usuario está autenticado y la animación de victoria concluyó -> Home/Perfil
        if (authProvider.isAuthenticated && !hold) {
          final user = authProvider.currentUser!;
          return HomeScreen(user: user);
        }

        // Si no está autenticado -> Pantalla de Login con Samurai
        return const LoginScreen();
      },
    );
  }
}

/// Pantalla principal temporal que da acceso al progreso, ranking y cerrar sesión
class HomeScreen extends StatelessWidget {
  final dynamic user;
  const HomeScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17),
      appBar: AppBar(
        title: const Text('Card Quest - Cuartel'),
        backgroundColor: const Color(0xFF1E1B2E),
        actions: [
          IconButton(
            tooltip: 'Progreso y Ranking',
            icon: const Icon(Icons.leaderboard, color: Color(0xFFD210EB)),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ProgressRankingScreen(currentUserId: user.uid),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Cerrar Sesión',
            icon: const Icon(Icons.logout, color: Colors.redAccent),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircleAvatar(
                radius: 40,
                backgroundColor: Color(0xFFD210EB),
                child: Icon(Icons.shield, size: 45, color: Colors.white),
              ),
              const SizedBox(height: 16),
              Text(
                '¡Bienvenido, ${user.displayName ?? user.email}!',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'UID: ${user.uid}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 30),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD210EB),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProgressRankingScreen(currentUserId: user.uid),
                    ),
                  );
                },
                icon: const Icon(Icons.military_tech, color: Colors.white),
                label: const Text('Ver Mi Progreso y Ranking', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
