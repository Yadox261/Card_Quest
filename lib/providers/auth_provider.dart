import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:card_quest/services/auth_service.dart';
import 'package:card_quest/services/progress_ranking_service.dart';
import 'package:card_quest/services/storage_service.dart';

/// Posibles estados de la autenticación
enum AuthStatus {
  uninitialized, // Al arrancar mientras se verifica el token previo
  authenticated,   // Sesión activa con usuario válido
  unauthenticated, // Sin sesión iniciada
}

/// Gestor de estado de autenticación (Capa de Estado / Provider).
/// Gestiona la reactividad de la sesión, loading, mensajes de error
/// y la inicialización automática del perfil en Cloud Firestore.
class AuthProvider with ChangeNotifier {
  final AuthService _authService;
  final ProgressRankingService _progressService;
  final StorageService _storageService;

  StreamSubscription<User?>? _authStateSubscription;

  User? _currentUser;
  AuthStatus _status = AuthStatus.uninitialized;
  bool _isLoading = false;
  String? _errorMessage;

  AuthProvider({
    AuthService? authService,
    ProgressRankingService? progressService,
    StorageService? storageService,
  })  : _authService = authService ?? AuthService(),
        _progressService = progressService ?? ProgressRankingService(),
        _storageService = storageService ?? StorageService() {
    _initAuthListener();
  }

  // Getters públicos
  User? get currentUser => _currentUser;
  AuthStatus get status => _status;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  /// Escucha en tiempo real si el usuario inicia o cierra sesión
  void _initAuthListener() {
    _authStateSubscription = _authService.authStateChanges.listen((user) {
      _currentUser = user;
      _status = user != null ? AuthStatus.authenticated : AuthStatus.unauthenticated;
      notifyListeners();
    });
  }

  /// Inicia sesión con correo y contraseña
  Future<bool> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.signIn(email: email, password: password);
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Registra un nuevo usuario, sube avatar si se seleccionó, e inicializa su documento en Firestore
  Future<bool> register({
    required String email,
    required String password,
    required String name,
    File? avatarFile,
  }) async {
    _setLoading(true);
    _clearError();

    try {
      final credential = await _authService.signUp(
        email: email,
        password: password,
        name: name,
      );

      final user = credential.user;
      if (user != null) {
        String? avatarUrl;

        // Subir avatar a Firebase Storage si el usuario seleccionó uno
        if (avatarFile != null) {
          try {
            avatarUrl = await _storageService.uploadAvatar(
              uid: user.uid,
              imageFile: avatarFile,
            );
            // Actualizar photoURL en FirebaseAuth
            await user.updatePhotoURL(avatarUrl);
          } catch (storageErr) {
            debugPrint('Advertencia: No se pudo subir el avatar: $storageErr');
          }
        }

        // Inicializar documento en Firestore según el esquema oficial (RF-01 / RF-11)
        await _progressService.initializeUserProfile(
          uid: user.uid,
          displayName: name.trim().isNotEmpty ? name.trim() : 'Samurai Novato',
          email: user.email,
          avatarUrl: avatarUrl,
        );
      }

      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  /// Actualiza la foto de perfil del usuario actual
  Future<String?> updateProfileImage(File newImageFile) async {
    if (_currentUser == null) return null;
    _setLoading(true);
    try {
      final url = await _storageService.uploadAvatar(
        uid: _currentUser!.uid,
        imageFile: newImageFile,
      );
      await _currentUser!.updatePhotoURL(url);
      await _progressService.updateAvatarUrl(uid: _currentUser!.uid, avatarUrl: url);
      notifyListeners();
      _setLoading(false);
      return url;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return null;
    }
  }

  /// Cierra la sesión activa
  Future<void> logout() async {
    _setLoading(true);
    try {
      await _authService.signOut();
    } catch (e) {
      _setError(e.toString());
    } finally {
      _setLoading(false);
    }
  }

  /// Envía correo de recuperación de contraseña
  Future<bool> sendPasswordReset(String email) async {
    _setLoading(true);
    _clearError();

    try {
      await _authService.sendPasswordReset(email);
      _setLoading(false);
      return true;
    } catch (e) {
      _setError(e.toString());
      _setLoading(false);
      return false;
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
  }

  @override
  void dispose() {
    _authStateSubscription?.cancel();
    super.dispose();
  }
}
