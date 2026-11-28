import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:card_quest/providers/auth_provider.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/services/storage_service.dart';
import 'package:card_quest/screens/login_screen.dart';
import 'package:card_quest/screens/progress_ranking_screen.dart';
import 'package:card_quest/screens/custom_cards_screen.dart';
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

  // Inicialización de Supabase para almacenamiento de imágenes (Storage)
  if (SupabaseConfig.supabaseUrl != 'TU_SUPABASE_URL') {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
    debugPrint('✅ Supabase conectado');
  } else {
    debugPrint('⚠️ Supabase no configurado aún en lib/supabase_config.dart');
  }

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

/// Pantalla principal que da acceso al progreso, cartas personalizadas y gestión de avatar
class HomeScreen extends StatefulWidget {
  final dynamic user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final StorageService _storageService = StorageService();
  bool _isUploadingAvatar = false;

  Future<void> _changeAvatar() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: Color(0xFFD210EB)),
              title: const Text('Elegir de Galería', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.gallery);
                if (picked != null) {
                  _uploadNewAvatar(File(picked.path));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFFD210EB)),
              title: const Text('Tomar Foto con Cámara', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.camera);
                if (picked != null) {
                  _uploadNewAvatar(File(picked.path));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadNewAvatar(File file) async {
    setState(() => _isUploadingAvatar = true);
    final authProvider = context.read<AuthProvider>();
    final newUrl = await authProvider.updateProfileImage(file);
    if (mounted) {
      setState(() => _isUploadingAvatar = false);
      if (newUrl != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Avatar actualizado en Firebase Storage!'),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(authProvider.errorMessage ?? 'Error al subir avatar'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser ?? widget.user;
    final photoUrl = currentUser?.photoURL;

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
                  builder: (_) => ProgressRankingScreen(currentUserId: currentUser.uid),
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
              // Avatar interactivo con botón de edición
              Stack(
                alignment: Alignment.center,
                children: [
                  CircleAvatar(
                    radius: 54,
                    backgroundColor: const Color(0xFFD210EB),
                    child: CircleAvatar(
                      radius: 50,
                      backgroundColor: const Color(0xFF2A2640),
                      backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                          ? NetworkImage(photoUrl)
                          : null,
                      child: (photoUrl == null || photoUrl.isEmpty)
                          ? const Icon(Icons.person, size: 55, color: Colors.white70)
                          : null,
                    ),
                  ),
                  if (_isUploadingAvatar)
                    const Positioned.fill(
                      child: CircleAvatar(
                        backgroundColor: Colors.black54,
                        child: CircularProgressIndicator(color: Colors.amber),
                      ),
                    ),
                  Positioned(
                    bottom: 0,
                    right: 0,
                    child: GestureDetector(
                      onTap: _isUploadingAvatar ? null : _changeAvatar,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF0F0E17), width: 2),
                        ),
                        child: const Icon(Icons.camera_alt, color: Colors.black, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _isUploadingAvatar ? null : _changeAvatar,
                icon: const Icon(Icons.edit, size: 16, color: Colors.amber),
                label: const Text(
                  'Cambiar Avatar (Firebase Storage)',
                  style: TextStyle(color: Colors.amber, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '¡Bienvenido, ${currentUser?.displayName ?? currentUser?.email}!',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'UID: ${currentUser?.uid}',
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
                      builder: (_) => ProgressRankingScreen(currentUserId: currentUser.uid),
                    ),
                  );
                },
                icon: const Icon(Icons.military_tech, color: Colors.white),
                label: const Text('Ver Mi Progreso y Ranking', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1E1B2E),
                  side: const BorderSide(color: Color(0xFFD210EB), width: 1.5),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const CustomCardsScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.style, color: Colors.amber),
                label: const Text('Cartas con Fotos (Firebase Storage)', style: TextStyle(color: Colors.white, fontSize: 16)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
