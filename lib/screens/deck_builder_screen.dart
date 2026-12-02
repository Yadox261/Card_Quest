import 'package:flutter/material.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/services/card_service.dart';
import 'package:card_quest/services/deck_service.dart';
import 'package:card_quest/screens/card_3d_rotation_modal.dart';

/// Pantalla para armar y personalizar el mazo de 8 cartas antes de entrar en combate
/// Implementa reglas estilo Clash Royale (8 cartas exactas) y manejo de zona segura
/// contra la barra de navegación de Android para evitar solapamiento de botones.
class DeckBuilderScreen extends StatefulWidget {
  final String userId;

  const DeckBuilderScreen({super.key, required this.userId});

  @override
  State<DeckBuilderScreen> createState() => _DeckBuilderScreenState();
}

class _DeckBuilderScreenState extends State<DeckBuilderScreen> {
  final CardService _cardService = CardService();
  final DeckService _deckService = DeckService();

  List<CardModel> _currentDeck = [];
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  /// Carga el mazo actual del jugador desde Firestore
  Future<void> _loadData() async {
    final deck = await _deckService.loadUserDeck(widget.userId);
    if (mounted) {
      setState(() {
        _currentDeck = List.from(deck);
        _isLoading = false;
      });
    }
  }

  /// Agrega una carta de la colección al mazo si no excede el límite de 8 cartas
  /// y si no existe ya una carta con el mismo nombre en el mazo.
  void _addCardToDeck(CardModel card) {
    final alreadyInDeck = _currentDeck.any(
      (c) => c.name.trim().toLowerCase() == card.name.trim().toLowerCase(),
    );
    if (alreadyInDeck) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚠️ "${card.name}" ya está en tu mazo. Deben ser 8 cartas diferentes.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (_currentDeck.length >= DeckService.maxDeckSize) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ Tu mazo ya tiene el máximo permitido de 8 cartas.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    setState(() {
      _currentDeck.add(card);
    });
  }

  /// Remueve una carta del mazo activo por su posición en la lista
  void _removeCardFromDeck(int index) {
    setState(() {
      _currentDeck.removeAt(index);
    });
  }

  /// Guarda el mazo en Firestore verificando que tenga exactamente 8 cartas
  Future<void> _saveDeck() async {
    if (_currentDeck.length != DeckService.maxDeckSize) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('⚠️ Tu mazo debe tener exactamente 8 cartas (actualmente tienes ${_currentDeck.length}).'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    await _deckService.saveUserDeck(widget.userId, _currentDeck);
    if (mounted) {
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('✅ ¡Mazo guardado con éxito! Se usará en tus batallas.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: const Color(0xFF0C0A17),
      appBar: AppBar(
        title: const Text('Constructor de Mazo', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF161226),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          TextButton.icon(
            onPressed: _isSaving ? null : _saveDeck,
            icon: _isSaving
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(color: Colors.amber, strokeWidth: 2))
                : const Icon(Icons.save, color: Colors.amber),
            label: const Text('GUARDAR', style: TextStyle(color: Colors.amber, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFFD210EB)))
          : Column(
              children: [
                // 1. RESUMEN DEL MAZO ACTUAL (8 CARTAS - Clash Royale)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  color: const Color(0xFF141124),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('TU MAZO DE BATALLA', style: TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.bold)),
                          Text(
                            '${_currentDeck.length} / ${DeckService.maxDeckSize} Cartas',
                            style: TextStyle(
                              color: _currentDeck.length == DeckService.maxDeckSize ? Colors.greenAccent : Colors.amber,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Text(
                        _currentDeck.length == DeckService.maxDeckSize ? 'Mazo Listo' : 'Faltan ${DeckService.maxDeckSize - _currentDeck.length}',
                        style: TextStyle(
                          color: _currentDeck.length == DeckService.maxDeckSize ? Colors.greenAccent : Colors.white38,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                // Carrusel horizontal de cartas en el mazo
                SizedBox(
                  height: 125,
                  child: _currentDeck.isEmpty
                      ? const Center(child: Text('Toca cartas de tu colección abajo para agregarlas al mazo.', style: TextStyle(color: Colors.white38, fontSize: 12)))
                      : ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          itemCount: _currentDeck.length,
                          itemBuilder: (ctx, idx) {
                            final card = _currentDeck[idx];
                            return _DeckSlotItem(
                              card: card,
                              onRemove: () => _removeCardFromDeck(idx),
                              onTap: () => Card3DRotationModal.show(context, card),
                            );
                          },
                        ),
                ),

                const Divider(color: Colors.white12, height: 1),

                // 2. COLECCIÓN COMPLETA DE CARTAS DISPONIBLES
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'COLECCIÓN DISPONIBLE (Toca + para agregar)',
                        style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1),
                      ),
                      Text('${_currentDeck.length}/${DeckService.maxDeckSize}', style: const TextStyle(color: Colors.amber, fontSize: 12, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),

                Expanded(
                  child: StreamBuilder<List<CardModel>>(
                    stream: _cardService.getCardsStream(),
                    builder: (context, snapshot) {
                      final availableCards = snapshot.data ?? [];

                      if (availableCards.isEmpty) {
                        return const Center(child: Text('No hay cartas registradas en la colección.', style: TextStyle(color: Colors.white38)));
                      }

                      return GridView.builder(
                        padding: EdgeInsets.fromLTRB(12, 8, 12, bottomInset + 32),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.68,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: availableCards.length,
                        itemBuilder: (context, index) {
                          final card = availableCards[index];
                          final isAlreadyInDeck = _currentDeck.any(
                            (c) => c.name.trim().toLowerCase() == card.name.trim().toLowerCase(),
                          );
                          return _CollectionCardTile(
                            card: card,
                            isAlreadyInDeck: isAlreadyInDeck,
                            onAdd: () => _addCardToDeck(card),
                            onTap: () => Card3DRotationModal.show(context, card),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

class _DeckSlotItem extends StatelessWidget {
  final CardModel card;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const _DeckSlotItem({
    required this.card,
    required this.onRemove,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 82,
        margin: const EdgeInsets.only(right: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B2E),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFD210EB).withOpacity(0.5)),
        ),
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(9)),
                    child: (card.imageUrl != null && card.imageUrl!.startsWith('http'))
                        ? Image.network(card.imageUrl!, fit: BoxFit.cover)
                        : (card.imageUrl != null && card.imageUrl!.startsWith('assets/')
                            ? Image.asset(card.imageUrl!, fit: BoxFit.cover)
                            : Container(color: const Color(0xFF241D3B), child: const Icon(Icons.style, color: Colors.white24))),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(3.0),
                  child: Text(
                    card.name,
                    style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
            Positioned(
              top: 2,
              right: 2,
              child: GestureDetector(
                onTap: onRemove,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.redAccent, shape: BoxShape.circle),
                  child: const Icon(Icons.close, size: 12, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CollectionCardTile extends StatelessWidget {
  final CardModel card;
  final bool isAlreadyInDeck;
  final VoidCallback onAdd;
  final VoidCallback onTap;

  const _CollectionCardTile({
    required this.card,
    required this.isAlreadyInDeck,
    required this.onAdd,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B2E),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                    child: (card.imageUrl != null && card.imageUrl!.startsWith('http'))
                        ? Image.network(card.imageUrl!, fit: BoxFit.cover)
                        : (card.imageUrl != null && card.imageUrl!.startsWith('assets/')
                            ? Image.asset(card.imageUrl!, fit: BoxFit.cover)
                            : Container(color: const Color(0xFF241D3B), child: const Icon(Icons.image, color: Colors.white24))),
                  ),
                  Positioned(
                    top: 4,
                    left: 4,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(4)),
                      child: Text('⚡${card.energyCost}', style: const TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(6.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    card.name,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    height: 26,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isAlreadyInDeck ? Colors.white12 : const Color(0xFFD210EB),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: isAlreadyInDeck ? null : onAdd,
                      icon: Icon(
                        isAlreadyInDeck ? Icons.check : Icons.add,
                        size: 14,
                        color: isAlreadyInDeck ? Colors.white54 : Colors.white,
                      ),
                      label: Text(
                        isAlreadyInDeck ? 'EN EL MAZO' : 'AGREGAR',
                        style: TextStyle(
                          color: isAlreadyInDeck ? Colors.white54 : Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
