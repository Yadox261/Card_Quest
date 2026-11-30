import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle, AssetManifest;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/services/card_service.dart';
import 'package:card_quest/services/card_txt_parser_service.dart';
import 'package:card_quest/supabase_config.dart';

/// Servicio de sincronización exacta.
/// Elimina duplicados de Firestore, lee las cartas reales de info_cartas.txt
/// y empareja cada una con su imagen exacta.
class AutoCardSyncService {
  final CardService _cardService = CardService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  SupabaseClient get _supabase => Supabase.instance.client;

  Future<void> syncAllCards() async {
    try {
      debugPrint('🔄 [AutoCardSync] Iniciando sincronización limpia...');

      // 1. Obtener cartas legítimas parseadas del TXT
      final parsedCards = await CardTxtParserService.parseCardsFromAssets();
      if (parsedCards.isEmpty) return;

      final validIds = parsedCards.map((c) => c.id).toSet();

      // 2. Limpieza de duplicados o documentos corruptos en Firestore
      final existingDocs = await _firestore.collection('cards').get();
      for (final doc in existingDocs.docs) {
        if (!validIds.contains(doc.id)) {
          debugPrint('🗑️ [AutoCardSync] Eliminando carta no válida/duplicada: ${doc.id}');
          await doc.reference.delete();
        }
      }

      // 3. Obtener lista de assets declarados
      final List<String> allAssets = await _loadAssetList();

      // 4. Sincronizar cada carta legítima
      for (final card in parsedCards) {
        final matchedAsset = _findExactAsset(card.name, card.id, allAssets);
        final existingCard = await _cardService.getCardById(card.id);

        String? finalImageUrl = existingCard?.imageUrl;

        // Si la imagen no está en Supabase o estaba asignada erróneamente a catedral_carmesi:
        final isWrongAssignment = finalImageUrl != null &&
            finalImageUrl.contains('catedral_carmesi') &&
            card.id != 'catedral_carmesi';

        if ((finalImageUrl == null || !finalImageUrl.startsWith('http') || isWrongAssignment) &&
            matchedAsset != null) {
          try {
            debugPrint('📤 [AutoCardSync] Subiendo imagen correcta para "${card.name}" ($matchedAsset)...');
            finalImageUrl = await _uploadAssetToSupabase(matchedAsset, card.id);
          } catch (e) {
            debugPrint('Aviso al subir asset: $e');
          }
        }

        final cardToSave = card.copyWith(
          imageUrl: finalImageUrl ?? matchedAsset,
        );

        await _firestore.collection('cards').doc(card.id).set(cardToSave.toMap());
        debugPrint('✅ [AutoCardSync] Carta lista: ${cardToSave.name} (img: ${cardToSave.imageUrl})');
      }

      debugPrint('🎉 [AutoCardSync] Sincronización completada. Total cartas válidas: ${parsedCards.length}');
    } catch (e, stack) {
      debugPrint('Aviso controlado en AutoCardSync: $e\n$stack');
    }
  }

  Future<List<String>> _loadAssetList() async {
    try {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      return manifest.listAssets();
    } catch (_) {
      return [
        'assets/Cartas/Samurai_errante.png',
        'assets/Cartas/Rey_Espectral.png',
        'assets/Cartas/Rosa_Eterna.png',
        'assets/Cartas/Guardia_Espectral.jpg',
        'assets/Cartas/Muro_de_Huesos.jpg',
        'assets/Cartas/Fuego_Infernal.jpg',
        'assets/Cartas/Catedral_Carmesi.jpg',
        'assets/Cartas/Catedral_sombría.png',
        'assets/Cartas/Veneno_de_la_Muerte.png',
      ];
    }
  }

  Future<String> _uploadAssetToSupabase(String assetPath, String cardId) async {
    final byteData = await rootBundle.load(assetPath);
    final bytes = byteData.buffer.asUint8List();

    final ext = assetPath.split('.').last.toLowerCase();
    final contentType = ext == 'png' ? 'image/png' : 'image/jpeg';
    final storagePath = 'cards/$cardId.$ext';

    await _supabase.storage.from(SupabaseConfig.cardQuestBucket).uploadBinary(
          storagePath,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );

    return _supabase.storage
        .from(SupabaseConfig.cardQuestBucket)
        .getPublicUrl(storagePath);
  }

  /// Emparejamiento preciso y estricto (evita que Catedral Carmesí coincida con otras)
  String? _findExactAsset(String cardName, String cardId, List<String> assets) {
    final targetId = _clean(cardId);

    // 1. Coincidencia directa por id normalizado
    for (final asset in assets) {
      if (!asset.startsWith('assets/Cartas/')) continue;
      if (asset.endsWith('.txt')) continue;

      final assetFile = asset.split('/').last.split('.').first;
      final cleanFile = _clean(assetFile);

      if (cleanFile == targetId) {
        return asset;
      }
    }

    // 2. Coincidencia por palabras clave completas
    for (final asset in assets) {
      if (!asset.startsWith('assets/Cartas/')) continue;
      if (asset.endsWith('.txt')) continue;

      final assetFile = asset.split('/').last.split('.').first;
      final cleanFile = _clean(assetFile);

      if (cleanFile.contains(targetId) || targetId.contains(cleanFile)) {
        return asset;
      }
    }

    return null;
  }

  static String _clean(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll(RegExp(r'ñ'), 'n')
        .replaceAll(RegExp(r'[^a-z0-9]'), '');
  }
}
