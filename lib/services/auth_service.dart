import 'package:firebase_auth/firebase_auth.dart';

/// Servicio de Autenticación (Capa de Servicios / Backend).
/// Encapsula todas las operaciones con FirebaseAuth para aislar la lógica
/// de la interfaz de usuario y del gestor de estado.
class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Stream reactivo que emite el estado del usuario (null si no está autenticado)
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Usuario actualmente autenticado (o null)
  User? get currentUser => _auth.currentUser;

  /// Inicia sesión con correo y contraseña
  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Ocurrió un error inesperado al iniciar sesión: $e';
    }
  }

  /// Registra una nueva cuenta y actualiza el nombre visible del usuario
  Future<UserCredential> signUp({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );

      // Asignar el nombre visible en el perfil de Firebase Auth
      if (credential.user != null && name.trim().isNotEmpty) {
        await credential.user!.updateDisplayName(name.trim());
        await credential.user!.reload();
      }

      return credential;
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Ocurrió un error inesperado en el registro: $e';
    }
  }

  /// Cierra la sesión activa en el dispositivo
  Future<void> signOut() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw 'Error al cerrar sesión: $e';
    }
  }

  /// Envía un correo electrónico para restablecer la contraseña
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw _handleAuthException(e);
    } catch (e) {
      throw 'Error al enviar correo de recuperación: $e';
    }
  }

  /// Convierte los códigos de error en inglés de Firebase a mensajes claros en español (RF-01)
  String _handleAuthException(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'El formato del correo electrónico no es válido.';
      case 'user-disabled':
        return 'Esta cuenta ha sido deshabilitada por el administrador.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Correo o contraseña incorrectos.';
      case 'email-already-in-use':
        return 'Este correo ya se encuentra registrado con otra cuenta.';
      case 'operation-not-allowed':
        return 'El inicio de sesión con correo y contraseña no está habilitado.';
      case 'weak-password':
        return 'La contraseña es demasiado débil (mínimo 6 caracteres).';
      case 'too-many-requests':
        return 'Demasiados intentos fallidos. Intenta más tarde.';
      case 'network-request-failed':
        return 'No hay conexión a internet. Verifica tu red.';
      default:
        return 'Error de autenticación (${e.code}): ${e.message ?? ''}';
    }
  }
}
