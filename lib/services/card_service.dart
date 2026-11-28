import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:card_quest/models/card_model.dart';

/// Servicio CRUD para la colección 'cards' en Cloud Firestore
class CardService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static const String collectionName = 'cards';

  CollectionReference<Map<String, dynamic>> get _collection =>
      _firestore.collection(collectionName);

  /// CREATE: Crea una nueva carta en Firestore
  Future<void> createCard(CardModel card) async {
    try {
      final docRef = card.id.isNotEmpty ? _collection.doc(card.id) : _collection.doc();
      final cardToSave = card.id.isNotEmpty ? card : card.copyWith(id: docRef.id);
      await docRef.set(cardToSave.toMap());
      debugPrint('✅ Carta creada en Firestore: ${cardToSave.name}');
    } catch (e) {
      debugPrint('Error al crear carta: $e');
      throw 'Error al guardar la carta en Firestore: $e';
    }
  }

  /// READ (Stream en tiempo real): Escucha todas las cartas
  Stream<List<CardModel>> getCardsStream() {
    return _collection.snapshots().map((snapshot) {
      return snapshot.docs
          .map((doc) => CardModel.fromMap(doc.data(), id: doc.id))
          .toList();
    });
  }

  /// READ (Documento único): Obtiene una carta por su ID
  Future<CardModel?> getCardById(String cardId) async {
    try {
      final doc = await _collection.doc(cardId).get();
      if (!doc.exists || doc.data() == null) return null;
      return CardModel.fromMap(doc.data()!, id: doc.id);
    } catch (e) {
      debugPrint('Error al leer carta: $e');
      return null;
    }
  }

  /// UPDATE: Actualiza los campos de una carta existente
  Future<void> updateCard(CardModel card) async {
    try {
      await _collection.doc(card.id).update(card.toMap());
      debugPrint('✅ Carta actualizada en Firestore: ${card.name}');
    } catch (e) {
      debugPrint('Error al actualizar carta: $e');
      throw 'Error al actualizar carta en Firestore: $e';
    }
  }

  /// DELETE: Elimina una carta por su ID
  Future<void> deleteCard(String cardId) async {
    try {
      await _collection.doc(cardId).delete();
      debugPrint('✅ Carta eliminada de Firestore: $cardId');
    } catch (e) {
      debugPrint('Error al eliminar carta: $e');
      throw 'Error al eliminar carta en Firestore: $e';
    }
  }
}
