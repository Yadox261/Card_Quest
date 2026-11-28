import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:card_quest/supabase_config.dart';

/// Servicio encargado del manejo de imágenes y almacenamiento en la nube con Supabase Storage.
/// Permite seleccionar imágenes desde la galería o cámara y subirlas a un bucket de Supabase,
/// generando la URL pública permanente para guardarla en Firestore o Auth.
class StorageService {
  final ImagePicker _picker = ImagePicker();

  /// Cliente de Supabase
  SupabaseClient get _supabase => Supabase.instance.client;

  /// Abre el selector de imágenes del sistema (Galería o Cámara)
  Future<XFile?> pickImage({ImageSource source = ImageSource.gallery}) async {
    try {
      final XFile? file = await _picker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      return file;
    } catch (e) {
      debugPrint('Error al seleccionar imagen: $e');
      return null;
    }
  }

  /// Sube un archivo a Supabase Storage y retorna la URL pública permanente.
  /// [file]: El archivo local en el dispositivo.
  /// [storagePath]: Ruta dentro del bucket (ej: 'avatars/usuario123.jpg' o 'cards/carta456.jpg').
  Future<String> uploadImage({
    required File file,
    required String storagePath,
    String bucketName = SupabaseConfig.cardQuestBucket,
  }) async {
    try {
      final bytes = await file.readAsBytes();
      final fileExt = file.path.split('.').last.toLowerCase();
      final contentType = fileExt == 'png' ? 'image/png' : 'image/jpeg';

      // Subir archivo al bucket de Supabase con sobrescritura permitida
      await _supabase.storage.from(bucketName).uploadBinary(
            storagePath,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true, // Reemplaza si ya existe
            ),
          );

      // Obtener la URL pública directa
      final String publicUrl = _supabase.storage
          .from(bucketName)
          .getPublicUrl(storagePath);

      debugPrint('✅ Imagen subida con éxito a Supabase: $publicUrl');
      return publicUrl;
    } on StorageException catch (e) {
      debugPrint('Supabase Storage Error: ${e.message} (status: ${e.statusCode})');
      throw 'Error en Supabase Storage: ${e.message}';
    } catch (e) {
      debugPrint('Error inesperado al subir a Supabase: $e');
      throw 'Ocurrió un error al subir la imagen: $e';
    }
  }

  /// Sube específicamente el avatar de un usuario
  Future<String> uploadAvatar({
    required String uid,
    required File imageFile,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'avatars/${uid}_$timestamp.jpg';
    return await uploadImage(file: imageFile, storagePath: path);
  }

  /// Sube una imagen personalizada para una carta
  Future<String> uploadCardImage({
    required String cardId,
    required File imageFile,
  }) async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final path = 'cards/${cardId}_$timestamp.jpg';
    return await uploadImage(file: imageFile, storagePath: path);
  }
}
