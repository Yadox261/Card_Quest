import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/services/card_service.dart';

/// Servicio para gestionar el mazo personalizado de 8 cartas de cada usuario (estilo Clash Royale).
/// Permite almacenar y recuperar la configuración de cartas preferidas en Cloud Firestore.
class DeckService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CardService _cardService = CardService();

  /// Tamaño reglamentario del mazo: exactamente 8 cartas
  static const int maxDeckSize = 8;

  /// Guarda la lista de IDs de cartas que componen el mazo del jugador en `users/{uid}`
  Future<void> saveUserDeck(String uid, List<CardModel> deck) async {
    final cardIds = deck.map((c) => c.id).toList();
    await _firestore.collection('users').doc(uid).set({
      'customDeck': cardIds,
      'deckUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Carga el mazo personalizado del usuario desde Firestore.
  /// Si el usuario no ha configurado uno aún o falla la red, retorna el mazo predeterminado de 8 cartas.
  Future<List<CardModel>> loadUserDeck(String uid) async {
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final data = doc.data();

      final List<dynamic>? savedIds = data?['customDeck'];

      if (savedIds != null && savedIds.isNotEmpty) {
        final List<CardModel> loadedDeck = [];
        for (final id in savedIds) {
          final card = await _cardService.getCardById(id.toString());
          if (card != null) {
            loadedDeck.add(card);
          }
        }
        if (loadedDeck.isNotEmpty) {
          return loadedDeck;
        }
      }
    } catch (_) {}

    // Mazo por defecto equilibrado si no hay uno guardado
    return _buildDefaultDeck();
  }

  /// Crea y retorna el mazo básico por defecto de 8 cartas
  List<CardModel> _buildDefaultDeck() {
    return [
      const CardModel(id: 'golpe_1', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
      const CardModel(id: 'golpe_2', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
      const CardModel(id: 'golpe_3', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
      const CardModel(id: 'escudo_1', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
      const CardModel(id: 'escudo_2', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
      const CardModel(id: 'escudo_3', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
      const CardModel(id: 'pocion_1', name: 'Poción', energyCost: 2, value: 6, type: CardType.heal, description: 'Cura 6 puntos de vida'),
      const CardModel(id: 'fuego_1', name: 'Fuego', energyCost: 2, value: 7, type: CardType.attack, description: 'Inflige 7 de daño'),
    ];
  }
}
