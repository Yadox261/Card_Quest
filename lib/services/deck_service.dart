import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/services/card_service.dart';

/// Servicio para gestionar el mazo personalizado de 8 cartas de cada usuario (estilo Clash Royale)
class DeckService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CardService _cardService = CardService();

  static const int maxDeckSize = 8;

  /// Guarda la lista de IDs de cartas que componen el mazo del jugador en users/{uid}/deck
  Future<void> saveUserDeck(String uid, List<CardModel> deck) async {
    final cardIds = deck.map((c) => c.id).toList();
    await _firestore.collection('users').doc(uid).set({
      'customDeck': cardIds,
      'deckUpdatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Carga el mazo personalizado del usuario.
  /// Si el usuario no ha configurado uno aún, crea el mazo predeterminado de 10 cartas.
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

    // Mazo por defecto si no hay uno guardado
    return _buildDefaultDeck();
  }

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
