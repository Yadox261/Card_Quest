import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rive/rive.dart' show RiveAnimation;
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/services/progress_ranking_service.dart';
import 'package:card_quest/services/deck_service.dart';
import 'package:card_quest/screens/card_3d_rotation_modal.dart';

/// Pantalla de Combate con Layout limpio, cartas compactas e ilustraciones completas (BoxFit.contain),
/// con ciclado de 8 cartas estilo Clash Royale (4 cartas en mano + 1 en slot "Siguiente").
class BattleScreen extends StatefulWidget {
  final String userId;
  final String userName;
  final int levelNumber;

  const BattleScreen({
    super.key,
    required this.userId,
    required this.userName,
    this.levelNumber = 1,
  });

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen> {
  final ProgressRankingService _rankingService = ProgressRankingService();
  final DeckService _deckService = DeckService();
  bool _hasSavedScore = false;

  @override
  void initState() {
    super.initState();
    _initBattle();
  }

  Future<void> _initBattle() async {
    final customDeck = await _deckService.loadUserDeck(widget.userId);
    if (!mounted) return;
    context.read<BattleProvider>().startBattle(
      levelNumber: widget.levelNumber,
      customDeck: customDeck,
    );
  }

  Future<void> _handleBattleEnd(BattleProvider battle) async {
    if (_hasSavedScore) return;

    if (battle.status == BattleStatus.victory) {
      _hasSavedScore = true;
      final score = battle.calculatedScore;
      await _rankingService.recordVictory(
        uid: widget.userId,
        completedLevel: battle.currentLevel.levelNumber,
        matchScore: score,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final battle = context.watch<BattleProvider>();

    if (battle.isGameOver) {
      _handleBattleEnd(battle);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF090812),
      appBar: AppBar(
        title: Text(
          'Nivel ${battle.currentLevel.levelNumber}: ${battle.currentLevel.enemyName}',
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        backgroundColor: const Color(0xFF141021),
        actions: [
          IconButton(
            tooltip: 'Reiniciar Batalla',
            icon: const Icon(Icons.refresh, color: Colors.amber),
            onPressed: () {
              setState(() => _hasSavedScore = false);
              _initBattle();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. ZONA SUPERIOR: ARENA DEL ENEMIGO (Rive, HP, Intención)
            _buildEnemyArena(battle),

            // 2. TABLERO DE COMBATE (Fondo Tablero.jpg + 4 Espacios Enemigo + 4 Espacios Jugador)
            Expanded(
              child: battle.isGameOver
                  ? _buildGameOverOverlay(battle)
                  : _buildBattleBoard(battle),
            ),

            // 3. STATUS DEL JUGADOR: HP (Vida), Escudo y Energía (Rayos)
            _buildPlayerStatusBar(battle),

            // 4. BANDEJA DE CARTAS ESTILO CLASH ROYALE (4 en mano arrastrables + Slot Siguiente)
            _buildClashRoyaleCardBar(battle),

            // 5. BARRA DE CONTROL INFERIOR (Terminar Turno limpia sin solapamientos)
            _buildBottomActionBar(battle),
          ],
        ),
      ),
    );
  }

  Widget _buildEnemyArena(BattleProvider battle) {
    final enemyMaxHp = battle.enemyMaxHp;
    final enemyHp = battle.enemyHp;
    final hpPercent = (enemyHp / max(1, enemyMaxHp)).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: const Color(0xFF130F21),
      child: Row(
        children: [
          Container(
            width: 65,
            height: 65,
            decoration: BoxDecoration(
              color: const Color(0xFF1E1733),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.redAccent.withOpacity(0.5)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: const RiveAnimation.asset(
                'assets/samurai-hero.riv',
                fit: BoxFit.cover,
                stateMachines: ['State Machine 1'],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      battle.currentLevel.enemyName,
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.white),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.redAccent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        battle.enemyIntent,
                        style: const TextStyle(color: Colors.redAccent, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: hpPercent,
                  backgroundColor: Colors.white12,
                  color: Colors.redAccent,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 2),
                Text(
                  'HP: $enemyHp / $enemyMaxHp',
                  style: const TextStyle(color: Colors.white60, fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Tablero con la textura assets/Tablero.jpg y los 4 espacios de cada bando
  Widget _buildBattleBoard(BattleProvider battle) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        image: DecorationImage(
          image: AssetImage('assets/Tablero.jpg'),
          fit: BoxFit.cover,
        ),
      ),
      child: Container(
        color: Colors.black.withOpacity(0.40), // Tinte suave para contraste óptimo
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            // FILA ENEMIGA (4 ESPACIOS)
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.shield_outlined, color: Colors.redAccent, size: 12),
                    SizedBox(width: 4),
                    Text(
                      'ZONA ENEMIGA',
                      style: TextStyle(color: Colors.redAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(BattleProvider.boardSlotsCount, (index) {
                    final card = battle.enemyBoard[index];
                    return _buildBoardSlot(
                      slotIndex: index,
                      card: card,
                      isPlayerSide: false,
                      onCardDropped: null,
                    );
                  }),
                ),
              ],
            ),

            // LÍNEA DIVISORIA CENTRAL DEL TABLERO
            Row(
              children: [
                const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: const Text(
                      '⚔️ ARRASTRA AQUÍ TUS CARTAS',
                      style: TextStyle(color: Colors.amber, fontSize: 9, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const Expanded(child: Divider(color: Colors.white24, thickness: 1)),
              ],
            ),

            // FILA DEL JUGADOR (4 ESPACIOS DONDE ARRASTRAR)
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(BattleProvider.boardSlotsCount, (index) {
                    final card = battle.playerBoard[index];
                    return _buildBoardSlot(
                      slotIndex: index,
                      card: card,
                      isPlayerSide: true,
                      onCardDropped: (droppedCard) {
                        battle.playCardToSlot(droppedCard, index);
                      },
                    );
                  }),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.shield, color: Colors.cyanAccent, size: 12),
                    SizedBox(width: 4),
                    Text(
                      'TU ZONA DE DEFENSA / ATAQUE',
                      style: TextStyle(color: Colors.cyanAccent, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// Espacio individual en el tablero (DragTarget si es del jugador)
  Widget _buildBoardSlot({
    required int slotIndex,
    required CardModel? card,
    required bool isPlayerSide,
    required void Function(CardModel)? onCardDropped,
  }) {
    final borderColor = isPlayerSide ? Colors.cyanAccent : Colors.redAccent;

    if (!isPlayerSide || onCardDropped == null) {
      return _renderSlotBox(card, borderColor, isHighlight: false);
    }

    return DragTarget<CardModel>(
      onWillAcceptWithDetails: (details) {
        final battle = context.read<BattleProvider>();
        return battle.isPlayerTurn &&
            !battle.isActionResolving &&
            battle.currentEnergy >= details.data.energyCost &&
            !battle.isGameOver;
      },
      onAcceptWithDetails: (details) {
        onCardDropped(details.data);
      },
      builder: (context, candidateData, rejectedData) {
        final isHovered = candidateData.isNotEmpty;
        return _renderSlotBox(card, isHovered ? Colors.amber : borderColor, isHighlight: isHovered);
      },
    );
  }

  Widget _renderSlotBox(CardModel? card, Color borderColor, {required bool isHighlight}) {
    return Container(
      width: 72,
      height: 94,
      decoration: BoxDecoration(
        color: isHighlight ? Colors.amber.withOpacity(0.25) : const Color(0xFF130E24).withOpacity(0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isHighlight ? Colors.amber : borderColor.withOpacity(0.65),
          width: isHighlight ? 2.0 : 1.2,
        ),
        boxShadow: isHighlight
            ? [BoxShadow(color: Colors.amber.withOpacity(0.5), blurRadius: 8, spreadRadius: 1)]
            : null,
      ),
      child: card == null
          ? Center(
              child: Icon(
                Icons.add_circle_outline,
                size: 20,
                color: borderColor.withOpacity(0.35),
              ),
            )
          : ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  (card.imageUrl != null && card.imageUrl!.startsWith('http'))
                      ? Image.network(card.imageUrl!, fit: BoxFit.cover)
                      : (card.imageUrl != null && card.imageUrl!.startsWith('assets/')
                          ? Image.asset(card.imageUrl!, fit: BoxFit.cover)
                          : Container(
                              color: const Color(0xFF231A3D),
                              child: Center(
                                child: Text(
                                  card.name,
                                  style: const TextStyle(color: Colors.white, fontSize: 8, fontWeight: FontWeight.bold),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )),
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Container(
                      color: Colors.black87,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '${card.type == CardType.attack ? "⚔️" : (card.type == CardType.defense ? "🛡️" : "💖")} ${card.value}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildPlayerStatusBar(BattleProvider battle) {
    final playerHp = battle.playerHp;
    final shield = battle.playerShield;
    final energy = battle.currentEnergy;
    final hpPercent = (playerHp / BattleProvider.maxPlayerHp).clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: const Color(0xFF181329),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.favorite, color: Colors.greenAccent, size: 16),
                    const SizedBox(width: 4),
                    Text(
                      'Tú: $playerHp / ${BattleProvider.maxPlayerHp}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    if (shield > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.cyanAccent.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text('🛡️ +$shield', style: const TextStyle(color: Colors.cyanAccent, fontSize: 11, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: hpPercent,
                  backgroundColor: Colors.white12,
                  color: Colors.greenAccent,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),

          // Contador de Energía estilo Clash Royale
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.amber.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber),
            ),
            child: Row(
              children: [
                const Icon(Icons.bolt, color: Colors.amber, size: 18),
                Text(
                  '$energy / ${BattleProvider.maxEnergy}',
                  style: const TextStyle(color: Colors.amber, fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Bandeja de 4 cartas activas en mano + Slot de "Siguiente" a la izquierda
  Widget _buildClashRoyaleCardBar(BattleProvider battle) {
    final hand = battle.hand;
    final nextCard = battle.nextCard;

    return Container(
      height: 185,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: const BoxDecoration(
        color: Color(0xFF110D1F),
        border: Border(top: BorderSide(color: Colors.white12, width: 1)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // Slot "Siguiente Carta" (Clash Royale Style)
          if (nextCard != null)
            _buildNextCardSlot(nextCard),

          if (nextCard != null)
            const VerticalDivider(color: Colors.white12, width: 14),

          // Las 4 cartas activas en mano (Arrastrables al tablero o jugables por toque)
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: hand.map((card) {
                final canPlay = battle.isPlayerTurn &&
                    !battle.isActionResolving &&
                    battle.currentEnergy >= card.energyCost &&
                    !battle.isGameOver;

                final cardWidget = _CompactBattleCard(
                  card: card,
                  canPlay: canPlay,
                  onPlay: () => battle.playCard(card),
                  onLongPress: () => Card3DRotationModal.show(context, card),
                );

                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: canPlay
                        ? Draggable<CardModel>(
                            data: card,
                            feedback: Material(
                              color: Colors.transparent,
                              child: SizedBox(
                                width: 85,
                                height: 130,
                                child: _CompactBattleCard(
                                  card: card,
                                  canPlay: true,
                                  onPlay: () {},
                                  onLongPress: () {},
                                ),
                              ),
                            ),
                            childWhenDragging: Opacity(
                              opacity: 0.25,
                              child: cardWidget,
                            ),
                            child: cardWidget,
                          )
                        : cardWidget,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNextCardSlot(CardModel nextCard) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text(
          'SIGUIENTE',
          style: TextStyle(color: Colors.white38, fontSize: 8, fontWeight: FontWeight.bold, letterSpacing: 0.5),
        ),
        const SizedBox(height: 4),
        Container(
          width: 52,
          height: 80,
          decoration: BoxDecoration(
            color: const Color(0xFF1C162E),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white24),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(7),
            child: (nextCard.imageUrl != null && nextCard.imageUrl!.startsWith('http'))
                ? Image.network(nextCard.imageUrl!, fit: BoxFit.contain)
                : (nextCard.imageUrl != null && nextCard.imageUrl!.startsWith('assets/')
                    ? Image.asset(nextCard.imageUrl!, fit: BoxFit.contain)
                    : const Icon(Icons.style, color: Colors.white24, size: 24)),
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActionBar(BattleProvider battle) {
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 8 + bottomInset),
      color: const Color(0xFF0E0B1A),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            battle.isPlayerTurn ? '✨ Tu Turno' : '⏳ Turno del rival...',
            style: TextStyle(
              color: battle.isPlayerTurn ? Colors.greenAccent : Colors.amber,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: battle.isPlayerTurn ? const Color(0xFFD210EB) : Colors.white24,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: (battle.isPlayerTurn && !battle.isActionResolving && !battle.isGameOver)
                ? () => battle.endPlayerTurn()
                : null,
            icon: const Icon(Icons.skip_next, size: 18, color: Colors.white),
            label: const Text('TERMINAR TURNO', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGameOverOverlay(BattleProvider battle) {
    final isWin = battle.status == BattleStatus.victory;
    final color = isWin ? Colors.amber : Colors.redAccent;

    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF1A142A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color, width: 2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isWin ? Icons.emoji_events : Icons.close, size: 50, color: color),
            const SizedBox(height: 8),
            Text(isWin ? '¡VICTORIA!' : 'DERROTA', style: TextStyle(color: color, fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(
              isWin ? '¡Puntaje: ${battle.calculatedScore} pts!' : 'Vuelve a intentarlo.',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: color, foregroundColor: Colors.black),
              onPressed: () {
                final nextLevel = isWin ? ((battle.currentLevel.levelNumber % 5) + 1) : widget.levelNumber;
                setState(() => _hasSavedScore = false);
                context.read<BattleProvider>().startBattle(levelNumber: nextLevel);
              },
              child: Text(isWin ? 'Siguiente Nivel' : 'Reintentar', style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Carta Compacta para la mano de batalla:
/// - Muestra la imagen completa reducida con BoxFit.contain (sin recortar nada)
/// - Costo de energía visible
/// - Al tocar se juega, y al mantener presionada se abre en grande en 3D
class _CompactBattleCard extends StatelessWidget {
  final CardModel card;
  final bool canPlay;
  final VoidCallback onPlay;
  final VoidCallback onLongPress;

  const _CompactBattleCard({
    required this.card,
    required this.canPlay,
    required this.onPlay,
    required this.onLongPress,
  });

  Color _typeColor(CardType type) {
    switch (type) {
      case CardType.attack:
        return Colors.redAccent;
      case CardType.defense:
        return Colors.blueAccent;
      case CardType.heal:
        return Colors.greenAccent;
      case CardType.special:
        return Colors.purpleAccent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _typeColor(card.type);

    return Opacity(
      opacity: canPlay ? 1.0 : 0.40,
      child: GestureDetector(
        onTap: canPlay ? onPlay : null,
        onLongPress: onLongPress,
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF1E1733),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: canPlay ? color : Colors.white12,
              width: canPlay ? 1.5 : 1.0,
            ),
            boxShadow: [
              if (canPlay)
                BoxShadow(
                  color: color.withOpacity(0.35),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Cabecera con Coste y Nombre
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                color: Colors.black45,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: Colors.amber,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '⚡${card.energyCost}',
                        style: const TextStyle(color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        card.name,
                        style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Imagen Reducida SIN RECORTAR (BoxFit.contain)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(3),
                  color: const Color(0xFF140F24),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: (card.imageUrl != null && card.imageUrl!.startsWith('http'))
                        ? Image.network(
                            card.imageUrl!,
                            fit: BoxFit.contain, // Imagen completa reducida sin recortar
                            errorBuilder: (ctx, err, stack) => _iconFallback(color),
                          )
                        : (card.imageUrl != null && card.imageUrl!.startsWith('assets/')
                            ? Image.asset(
                                card.imageUrl!,
                                fit: BoxFit.contain,
                                errorBuilder: (ctx, err, stack) => _iconFallback(color),
                              )
                            : _iconFallback(color)),
                  ),
                ),
              ),

              // 3. Botón de Acción inferior
              Container(
                height: 24,
                decoration: BoxDecoration(
                  color: canPlay ? color : Colors.white12,
                  borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
                ),
                child: Center(
                  child: Text(
                    canPlay ? '+${card.value} JUGAR' : 'BLOQ',
                    style: TextStyle(
                      color: canPlay ? Colors.white : Colors.white38,
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _iconFallback(Color color) {
    return Center(
      child: Icon(
        card.type == CardType.attack
            ? Icons.colorize
            : (card.type == CardType.defense ? Icons.shield : Icons.favorite),
        size: 26,
        color: color,
      ),
    );
  }
}
