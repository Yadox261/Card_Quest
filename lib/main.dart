import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:card_quest/providers/auth_provider.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/providers/connectivity_provider.dart';
import 'package:card_quest/services/storage_service.dart';
import 'package:card_quest/screens/login_screen.dart';
import 'package:card_quest/screens/home_screen.dart';
import 'package:card_quest/services/auto_card_sync_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:card_quest/supabase_config.dart';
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

  // Habilitar persistencia y caché offline de Firestore (Modo Offline)
  try {
    FirebaseFirestore.instance.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    debugPrint('✅ Firestore modo offline y persistencia activados');
  } catch (e) {
    debugPrint('Aviso persistencia Firestore: $e');
  }

  // Inicialización de Supabase para almacenamiento de imágenes (Storage)
  if (SupabaseConfig.supabaseUrl != 'TU_SUPABASE_URL') {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
    debugPrint('✅ Supabase conectado');

    // Auto-sincronizar dinámicamente cartas desde info_cartas.txt y assets/Cartas
    AutoCardSyncService().syncAllCards();
  } else {
    debugPrint('⚠️ Supabase no configurado aún en lib/supabase_config.dart');
  }

  // Proveedores globales con MultiProvider (Clean Architecture con Provider)
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => BattleProvider()),
        ChangeNotifierProvider(create: (_) => ConnectivityProvider()),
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
