import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/models/level_config.dart';

/// Posibles estados del combate
enum BattleStatus {
  inProgress, // Combate activo en curso
  victory,    // El enemigo fue derrotado (enemyHp <= 0)
  defeat,     // El jugador fue derrotado (playerHp <= 0)
}

/// Gestor de estado del combate ajustado estrictamente a las reglas de la Sección 6
/// del documento de requerimientos oficiales de Card Quest.
class BattleProvider with ChangeNotifier {
  // ============================================================
  // 1. REGLAS DE VIDA (Jugador: 30 HP máx, Enemigo según nivel)
  // ============================================================

  /// Jugador: 30 de vida máxima fija (Sección 6)
  static const int maxPlayerHp = 30;
  int _playerHp = maxPlayerHp;

  /// Nivel actual y configuración del enemigo
  LevelConfig _currentLevel = LevelConfig.officialLevels[0];
  int _enemyHp = 18;

  /// Escudo del jugador (persiste durante el turno enemigo y se reinicia al inicio de su turno)
  int _playerShield = 0;

  /// Getters de lectura
  int get playerHp => _playerHp;
  int get enemyHp => _enemyHp;
  int get enemyMaxHp => _currentLevel.enemyMaxHealth;
  int get playerShield => _playerShield;
  LevelConfig get currentLevel => _currentLevel;

  // ============================================================
  // 2. ENERGÍA Y TURNOS
  // ============================================================

  /// Jugador: 3 de energía por turno (Sección 6)
  static const int maxEnergy = 3;
  int _currentEnergy = maxEnergy;
  int get currentEnergy => _currentEnergy;

  /// Contador de turnos completados (usado en la fórmula de puntaje)
  int _turnsCompleted = 0;
  int get turnsCompleted => _turnsCompleted;

  /// Turno actual: true = Jugador, false = Enemigo
  bool _isPlayerTurn = true;
  bool get isPlayerTurn => _isPlayerTurn;

  /// Bandera para evitar dobles ejecuciones mientras se procesa una acción (RF-08)
  bool _isActionResolving = false;
  bool get isActionResolving => _isActionResolving;

  /// El enemigo cura 4 puntos una sola vez por combate si su vida es <= 30% (Sección 6)
  bool _enemyHasHealedOnce = false;

  /// Intención del enemigo para mostrar en la interfaz (RF-07)
  String _enemyIntent = 'Atacar';
  String get enemyIntent => _enemyIntent;

  // ============================================================
  // 3. MAZO, CICLADO Y TABLERO (4 espacios para Jugador y 4 para Enemigo)
  // ============================================================

  static const int maxHandSize = 4; // 4 cartas visibles en mano como Clash Royale
  static const int boardSlotsCount = 4; // 4 casillas en el tablero por lado

  final List<CardModel> _deck = []; // Cola de rotación
  final List<CardModel> _hand = [];

  // Tablero: 4 espacios para jugador y 4 para enemigo
  final List<CardModel?> _playerBoard = List.filled(boardSlotsCount, null);
  final List<CardModel?> _enemyBoard = List.filled(boardSlotsCount, null);

  List<CardModel> get hand => List.unmodifiable(_hand);
  List<CardModel> get deck => List.unmodifiable(_deck);
  List<CardModel?> get playerBoard => List.unmodifiable(_playerBoard);
  List<CardModel?> get enemyBoard => List.unmodifiable(_enemyBoard);
  List<CardModel> get discardPile => const []; // En Clash Royale no hay descarte estático, cicla a la cola

  /// Siguiente carta en el ciclo (próxima a entrar en mano, como en Clash Royale)
  CardModel? get nextCard => _deck.isNotEmpty ? _deck.first : null;

  // Deck de cartas del enemigo
  final List<CardModel> _enemyDeck = [];

  // ============================================================
  // 4. ESTADO DE LA BATALLA Y RESULTADOS
  // ============================================================

  BattleStatus _status = BattleStatus.inProgress;
  BattleStatus get status => _status;
  bool get isGameOver => _status != BattleStatus.inProgress;

  /// Puntuación final calculada al ganar: max(0, 100 * nivel + 5 * vidaRestante - 2 * turnos)
  int _calculatedScore = 0;
  int get calculatedScore => _calculatedScore;

  // ============================================================
  // INICIALIZACIÓN DE LA BATALLA
  // ============================================================

  BattleProvider({int levelNumber = 1}) {
    startBattle(levelNumber: levelNumber);
  }

  /// Inicia el combate configurando el nivel solicitado (1 a 5) y el mazo personalizado
  void startBattle({int levelNumber = 1, List<CardModel>? customDeck}) {
    final levelIndex = (levelNumber - 1).clamp(0, LevelConfig.officialLevels.length - 1);
    _currentLevel = LevelConfig.officialLevels[levelIndex];

    _playerHp = maxPlayerHp;
    _enemyHp = _currentLevel.enemyMaxHealth;
    _playerShield = 0;
    _currentEnergy = maxEnergy;
    _turnsCompleted = 0;
    _isPlayerTurn = true;
    _isActionResolving = false;
    _enemyHasHealedOnce = false;
    _status = BattleStatus.inProgress;
    _calculatedScore = 0;
    _updateEnemyIntent();

    _deck.clear();
    _hand.clear();
    _enemyDeck.clear();

    for (int i = 0; i < boardSlotsCount; i++) {
      _playerBoard[i] = null;
      _enemyBoard[i] = null;
    }

    if (customDeck != null && customDeck.isNotEmpty) {
      _deck.addAll(customDeck);
    } else {
      // Mazo inicial estándar de 8 cartas
      _deck.addAll([
        const CardModel(id: 'golpe_1', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'golpe_2', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'golpe_3', name: 'Golpe', energyCost: 1, value: 4, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'escudo_1', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'escudo_2', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'escudo_3', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'pocion_1', name: 'Poción', energyCost: 2, value: 6, type: CardType.heal, description: 'Cura 6 puntos de vida'),
        const CardModel(id: 'fuego_1', name: 'Fuego', energyCost: 2, value: 7, type: CardType.attack, description: 'Inflige 7 de daño de fuego'),
      ]);
    }

    // Configurar baraja temática para el enemigo según el nivel
    _enemyDeck.addAll([
      CardModel(id: 'e_atk1', name: 'Garra Sombría', energyCost: 1, value: _currentLevel.enemyDamage, type: CardType.attack, description: 'Ataque enemigo'),
      CardModel(id: 'e_atk2', name: 'Embate Feroz', energyCost: 1, value: _currentLevel.enemyDamage, type: CardType.attack, description: 'Ataque enemigo'),
      const CardModel(id: 'e_def1', name: 'Armadura Oscura', energyCost: 1, value: 4, type: CardType.defense, description: 'Escudo del enemigo'),
      const CardModel(id: 'e_heal1', name: 'Regeneración', energyCost: 2, value: 4, type: CardType.heal, description: 'Cura 4 HP'),
      CardModel(id: 'e_atk3', name: 'Golpe Brutal', energyCost: 2, value: _currentLevel.enemyDamage + 2, type: CardType.attack, description: 'Ataque fuerte'),
    ]);

    // Comienza el combate con el mazo barajado y mano cargada
    _shuffleDeck();
    _drawCardsUntilFull(); // Al iniciar roba 4 cartas a la mano
    notifyListeners();
  }

  // ============================================================
  // ACCIÓN DEL JUGADOR: COLOCAR / JUGAR CARTA EN UN ESPACIO DEL TABLERO
  // ============================================================

  /// Permite arrastrar y jugar una carta en 1 de los 4 espacios del tablero del jugador (0 a 3)
  bool playCardToSlot(CardModel card, int slotIndex) {
    if (slotIndex < 0 || slotIndex >= boardSlotsCount) return false;
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return false;
    if (!_hand.contains(card)) return false;
    if (_currentEnergy < card.energyCost) return false;

    _isActionResolving = true;

    // Descontar costo de energía
    _currentEnergy -= card.energyCost;

    // Colocar carta en el espacio del tablero del jugador
    _playerBoard[slotIndex] = card;

    // Aplicar efecto de la carta
    switch (card.type) {
      case CardType.attack:
        _enemyHp = max(0, _enemyHp - card.value);
        break;
      case CardType.defense:
        _playerShield += card.value;
        break;
      case CardType.heal:
        _playerHp = min(maxPlayerHp, _playerHp + card.value);
        break;
      case CardType.special:
        break;
    }

    // CICLADO CLASH ROYALE:
    // Al jugar la carta, se remueve de la mano y se manda al final del mazo (cola).
    // Inmediatamente entra la siguiente carta disponible al slot libre de mano.
    _hand.remove(card);
    _deck.add(card); // Pasa al final del ciclo

    if (_deck.isNotEmpty) {
      _hand.add(_deck.removeAt(0)); // Entra la siguiente carta de la cola
    }

    _updateEnemyIntent();
    _checkBattleEnd();

    _isActionResolving = false;
    notifyListeners();
    return true;
  }

  /// Método compatible por si se toca directamente la carta (busca el primer espacio libre o el índice 0)
  bool playCard(CardModel card) {
    int targetSlot = _playerBoard.indexWhere((slot) => slot == null);
    if (targetSlot == -1) targetSlot = 0;
    return playCardToSlot(card, targetSlot);
  }

  // ============================================================
  // TURNO DEL ENEMIGO (RF-09 / Sección 6 + JUEGO DE CARTAS EN SU TABLERO)
  // ============================================================

  Future<void> endPlayerTurn() async {
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return;

    _isActionResolving = true;
    _isPlayerTurn = false;
    _turnsCompleted++;
    notifyListeners();

    // Pausa visual para la animación/acción del rival (1 segundo)
    await Future.delayed(const Duration(milliseconds: 1000));

    // Regla de IA del enemigo (Sección 6):
    // "Si su vida es 30% o menos, cura 4 puntos una sola vez por combate; en otro caso ataca con su daño configurado"
    final enemyHpThreshold = (_currentLevel.enemyMaxHealth * 0.30).ceil();

    CardModel enemyCard;
    if (_enemyHp <= enemyHpThreshold && !_enemyHasHealedOnce) {
      // Curación del enemigo (una sola vez)
      enemyCard = const CardModel(
        id: 'e_heal',
        name: 'Regeneración',
        energyCost: 2,
        value: 4,
        type: CardType.heal,
        description: 'El enemigo cura 4 puntos de vida',
      );
      _enemyHp = min(_currentLevel.enemyMaxHealth, _enemyHp + 4);
      _enemyHasHealedOnce = true;
    } else {
      // Ataque del enemigo utilizando su carta de combate
      enemyCard = CardModel(
        id: 'e_atk_${DateTime.now().millisecondsSinceEpoch}',
        name: '${_currentLevel.enemyName} - Golpe',
        energyCost: 1,
        value: _currentLevel.enemyDamage,
        type: CardType.attack,
        description: 'Ataque feroz del enemigo',
      );

      int remainingDamage = _currentLevel.enemyDamage;

      // El escudo absorbe daño antes que la vida
      if (_playerShield > 0) {
        final absorbed = min(_playerShield, remainingDamage);
        _playerShield -= absorbed;
        remainingDamage -= absorbed;
      }

      // El remanente reduce la vida (nunca baja de cero)
      if (remainingDamage > 0) {
        _playerHp = max(0, _playerHp - remainingDamage);
      }
    }

    // Colocar la carta del enemigo en uno de sus 4 espacios (primer espacio libre o rotación)
    int enemySlot = _enemyBoard.indexWhere((slot) => slot == null);
    if (enemySlot == -1) {
      enemySlot = _turnsCompleted % boardSlotsCount;
    }
    _enemyBoard[enemySlot] = enemyCard;

    _checkBattleEnd();

    if (!isGameOver) {
      _startPlayerTurn();
    } else {
      _isActionResolving = false;
      notifyListeners();
    }
  }

  /// Al iniciar cada turno del jugador:
  /// - Su escudo vuelve a cero
  /// - Su energía vuelve a 3
  /// - La mano mantiene sus 4 cartas activas en ciclo
  void _startPlayerTurn() {
    _isPlayerTurn = true;
    _playerShield = 0;
    _currentEnergy = maxEnergy;
    _drawCardsUntilFull();
    _updateEnemyIntent();
    _isActionResolving = false;
    notifyListeners();
  }

  /// Llena la mano hasta tener 4 cartas activas del ciclo
  void _drawCardsUntilFull() {
    while (_hand.length < maxHandSize && _deck.isNotEmpty) {
      _hand.add(_deck.removeAt(0));
    }
  }

  void _shuffleDeck() {
    _deck.shuffle(Random());
  }

  void _updateEnemyIntent() {
    final enemyHpThreshold = (_currentLevel.enemyMaxHealth * 0.30).ceil();
    if (_enemyHp <= enemyHpThreshold && !_enemyHasHealedOnce) {
      _enemyIntent = 'Curar (+4 HP)';
    } else {
      _enemyIntent = 'Atacar (${_currentLevel.enemyDamage} Daño)';
    }
  }

  // ============================================================
  // EVALUACIÓN DE VICTORIA / DERROTA Y FÓRMULA DE PUNTAJE (Sección 6)
  // ============================================================

  void _checkBattleEnd() {
    if (_enemyHp <= 0) {
      _status = BattleStatus.victory;
      // Fórmula oficial: max(0, 100 * nivel + 5 * vidaRestante - 2 * turnos)
      final scoreFormula = (100 * _currentLevel.levelNumber) +
          (5 * _playerHp) -
          (2 * _turnsCompleted);
      _calculatedScore = max(0, scoreFormula);
    } else if (_playerHp <= 0) {
      _status = BattleStatus.defeat;
      _calculatedScore = 0; // Una derrota no suma puntaje
    }
  }
}
