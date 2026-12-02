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

/// Gestor de estado del combate ajustado a las reglas de la Sección 6
/// del documento de requerimientos oficiales de Card Quest, ampliado con:
/// - Tablero táctico de 4 vs 4 carriles.
/// - Habilidades reales de cartas especiales, estructuras, campos y veneno.
/// - IA enemiga equipada con su propio mazo de cartas con ilustraciones.
class BattleProvider with ChangeNotifier {
  // ============================================================
  // 1. REGLAS DE VIDA Y ESCUDO (Jugador: 30 HP máx, Enemigo según nivel)
  // ============================================================

  /// Jugador: 30 de vida máxima fija (Sección 6)
  static const int maxPlayerHp = 30;
  int _playerHp = maxPlayerHp;

  /// Nivel actual y configuración del enemigo
  LevelConfig _currentLevel = LevelConfig.officialLevels[0];
  int _enemyHp = 18;

  /// Escudo del jugador (persiste durante el turno enemigo y se reinicia al inicio de su turno)
  int _playerShield = 0;

  /// Escudo del enemigo generado por estructuras/cartas defensivas (ej. Muro de Huesos)
  int _enemyShield = 0;

  /// Estado de veneno activo sobre el enemigo (turnos restantes y daño por turno)
  int _enemyPoisonTurns = 0;
  int _enemyPoisonDamage = 0;

  /// Bono acumulado por hechizos de Bosque Lunar jugados durante la batalla
  int _bosqueLunarSpellBonus = 0;

  /// Getters de lectura
  int get playerHp => _playerHp;
  int get enemyHp => _enemyHp;
  int get enemyMaxHp => _currentLevel.enemyMaxHealth;
  int get playerShield => _playerShield;
  int get enemyShield => _enemyShield;
  int get enemyPoisonTurns => _enemyPoisonTurns;
  int get enemyPoisonDamage => _enemyPoisonDamage;
  LevelConfig get currentLevel => _currentLevel;

  // ============================================================
  // 2. ENERGÍA, BONOS PASIVOS Y TURNOS
  // ============================================================

  /// Energía base por turno (Sección 6)
  static const int maxEnergy = 3;
  int _currentEnergy = maxEnergy;
  int get currentEnergy => _currentEnergy;

  /// Energía máxima efectiva sumando bonos de estructuras activas (ej. Catedral Sombría: +1)
  int get effectiveMaxEnergy => maxEnergy + _calculateBoardEnergyBonus();

  /// Bono pasivo de daño otorgado por cartas de Campo activas (ej. Catedral Carmesí: +2)
  int get damageBonus => _calculateBoardDamageBonus();

  /// Bono de poder otorgado por Bosque Lunar (+1 a cartas de tipo Maga / Magia)
  int get magaPowerBonus => _calculateBosqueLunarBonus();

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

  /// Próxima carta real que la IA jugará en su turno
  CardModel? _plannedEnemyCard;
  CardModel? get plannedEnemyCard => _plannedEnemyCard;

  /// Última carta jugada por el enemigo para mostrarla visualmente en pantalla
  CardModel? _lastEnemyPlayedCard;
  CardModel? get lastEnemyPlayedCard => _lastEnemyPlayedCard;

  /// Resumen breve del último evento ocurrido en combate para feedback visual
  String _lastBattleLog = 'Arrastra tus cartas a cualquiera de tus 4 espacios';
  String get lastBattleLog => _lastBattleLog;

  /// Mensaje temporal cuando una tropa o estructura del jugador es destruida en el tablero
  String? _lastUnitFallenMessage;
  String? get lastUnitFallenMessage => _lastUnitFallenMessage;

  void clearUnitFallenMessage() {
    _lastUnitFallenMessage = null;
  }

  // ============================================================
  // 3. MAZO, CICLADO Y TABLERO (4 espacios para Jugador y 4 para Enemigo)
  // ============================================================

  /// Cantidad máxima de cartas que el jugador mantiene activas y visibles en su mano (estilo Clash Royale)
  static const int maxHandSize = 4;

  /// Cantidad de casillas/espacios tácticos disponibles en el tablero para cada bando
  static const int boardSlotsCount = 4;

  /// Mazo de rotación continua (cola de cartas por salir)
  final List<CardModel> _deck = [];

  /// Mano actual visible de 4 cartas
  final List<CardModel> _hand = [];

  /// Tablero del jugador: almacena las cartas colocadas en las 4 casillas (0 a 3) y su vida restante
  final List<CardModel?> _playerBoard = List.filled(boardSlotsCount, null);
  final List<int> _playerBoardHp = List.filled(boardSlotsCount, 0);

  /// Objetos equipados a cada tropa aliada (ej. Rosa Eterna); se destruyen si la tropa cae
  final List<CardModel?> _equippedObjects = List.filled(boardSlotsCount, null);

  /// Controla qué tropas aliadas ya atacaron manualmente en el turno actual
  final List<bool> _playerUnitAttacked = List.filled(boardSlotsCount, false);

  /// Tablero del enemigo: almacena las cartas jugadas por la IA en sus 4 casillas y su vida restante
  final List<CardModel?> _enemyBoard = List.filled(boardSlotsCount, null);
  final List<int> _enemyBoardHp = List.filled(boardSlotsCount, 0);

  List<CardModel> get hand => List.unmodifiable(_hand);
  List<CardModel> get deck => List.unmodifiable(_deck);
  List<CardModel?> get playerBoard => List.unmodifiable(_playerBoard);
  List<int> get playerBoardHp => List.unmodifiable(_playerBoardHp);
  List<CardModel?> get equippedObjects => List.unmodifiable(_equippedObjects);
  List<bool> get playerUnitAttacked => List.unmodifiable(_playerUnitAttacked);
  List<CardModel?> get enemyBoard => List.unmodifiable(_enemyBoard);
  List<int> get enemyBoardHp => List.unmodifiable(_enemyBoardHp);
  List<CardModel> get discardPile => const []; // En Clash Royale no hay descarte estático, cicla a la cola

  /// Siguiente carta en el ciclo (próxima a entrar en mano, mostrada en el slot de previsualización)
  CardModel? get nextCard => _deck.isNotEmpty ? _deck.first : null;

  /// Baraja temática de cartas reales con imágenes que la IA enemiga utiliza durante la partida
  final List<CardModel> _enemyDeck = [];
  final Random _random = Random();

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
    _enemyShield = 0;
    _enemyPoisonTurns = 0;
    _enemyPoisonDamage = 0;
    _bosqueLunarSpellBonus = 0;
    _currentEnergy = maxEnergy;
    _turnsCompleted = 0;
    _isPlayerTurn = true;
    _isActionResolving = false;
    _enemyHasHealedOnce = false;
    _status = BattleStatus.inProgress;
    _calculatedScore = 0;
    _lastEnemyPlayedCard = null;
    _lastBattleLog = '¡Combate iniciado contra ${_currentLevel.enemyName}!';

    _deck.clear();
    _hand.clear();
    _enemyDeck.clear();

    for (int i = 0; i < boardSlotsCount; i++) {
      _playerBoard[i] = null;
      _playerBoardHp[i] = 0;
      _equippedObjects[i] = null;
      _playerUnitAttacked[i] = false;
      _enemyBoard[i] = null;
      _enemyBoardHp[i] = 0;
    }

    if (customDeck != null && customDeck.isNotEmpty) {
      _deck.addAll(customDeck);
    } else {
      // Mazo inicial estándar de 8 cartas (objetos/efectos instantáneos para mantener fluido el tablero)
      _deck.addAll([
        const CardModel(id: 'golpe_1', name: 'Golpe', energyCost: 1, value: 4, category: CardCategory.efecto, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'golpe_2', name: 'Golpe', energyCost: 1, value: 4, category: CardCategory.efecto, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'golpe_3', name: 'Golpe', energyCost: 1, value: 4, category: CardCategory.efecto, type: CardType.attack, description: 'Inflige 4 de daño'),
        const CardModel(id: 'escudo_1', name: 'Escudo', energyCost: 1, value: 5, category: CardCategory.objeto, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'escudo_2', name: 'Escudo', energyCost: 1, value: 5, category: CardCategory.objeto, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'escudo_3', name: 'Escudo', energyCost: 1, value: 5, category: CardCategory.objeto, type: CardType.defense, description: 'Añade 5 de escudo'),
        const CardModel(id: 'pocion_1', name: 'Poción', energyCost: 2, value: 6, category: CardCategory.objeto, type: CardType.heal, description: 'Cura 6 puntos de vida'),
        const CardModel(id: 'fuego_1', name: 'Fuego', energyCost: 2, value: 7, category: CardCategory.efecto, type: CardType.attack, description: 'Inflige 7 de daño de fuego'),
      ]);
    }

    // Baraja real con ilustraciones de assets/Cartas para la IA enemiga (escalada al nivel)
    _enemyDeck.addAll([
      CardModel(
        id: 'e_guardia',
        name: 'Guardia Espectral',
        energyCost: 1,
        attack: 1,
        health: 2,
        value: _currentLevel.enemyDamage,
        category: CardCategory.tropa,
        type: CardType.attack,
        affinity: 'Oscura',
        ability: 'Tropa enemiga: golpea al entrar en juego.',
        imageUrl: 'assets/Cartas/Guardia_Espectral.jpg',
      ),
      CardModel(
        id: 'e_samurai',
        name: 'Samurái Errante',
        energyCost: 3,
        attack: 2,
        health: 4,
        value: _currentLevel.enemyDamage,
        category: CardCategory.tropa,
        type: CardType.attack,
        affinity: 'Sangre',
        ability: 'Guerrero resistente en el carril enemigo.',
        imageUrl: 'assets/Cartas/Samurai_errante.png',
      ),
      const CardModel(
        id: 'e_muro',
        name: 'Muro de Huesos',
        energyCost: 1,
        attack: 0,
        health: 4,
        value: 4,
        category: CardCategory.estructura,
        type: CardType.defense,
        affinity: 'Oscura',
        ability: 'Otorga +4 de escudo al jefe y bloquea el carril.',
        imageUrl: 'assets/Cartas/Muro_de_Huesos.jpg',
      ),
      CardModel(
        id: 'e_fuego',
        name: 'Fuego Infernal',
        energyCost: 2,
        attack: 0,
        health: 0,
        value: _currentLevel.enemyDamage + 1,
        category: CardCategory.efecto,
        type: CardType.attack,
        affinity: 'Fuego',
        ability: 'Hechizo directo contra el jugador.',
        imageUrl: 'assets/Cartas/Fuego_Infernal.jpg',
      ),
    ]);

    // Comienza el combate con el mazo barajado, mano cargada y primera intención enemiga lista
    _shuffleDeck();
    _drawCardsUntilFull(); // Al iniciar roba 4 cartas a la mano
    _plannedEnemyCard = _chooseNextEnemyCard();
    _refreshEnemyIntentText();
    notifyListeners();
  }

  // ============================================================
  // REGLAS DE COLOCACIÓN Y HABILIDADES ESPECIALES
  // ============================================================

  /// Indica si la carta permanece físicamente sobre el tablero (Tropa, Estructura o Campo)
  /// o si es un consumible instantáneo (Objeto o Efecto).
  bool isPermanentBoardCard(CardModel card) {
    return card.category == CardCategory.tropa ||
        card.category == CardCategory.estructura ||
        card.category == CardCategory.campo;
  }

  /// Verifica si es válido soltar [card] sobre el espacio [slotIndex] del tablero jugador.
  /// - Tropas/Estructuras/Campos requieren que la casilla esté vacía para no sobrescribir aliados.
  /// - Objetos/Efectos pueden soltarse sobre cualquier casilla (incluso ocupadas).
  bool canPlaceCardAtSlot(CardModel card, int slotIndex) {
    if (slotIndex < 0 || slotIndex >= boardSlotsCount) return false;
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return false;
    if (_currentEnergy < card.energyCost) return false;

    if (isPermanentBoardCard(card)) {
      return _playerBoard[slotIndex] == null;
    }
    return true;
  }

  /// Calcula el bono total de daño otorgado por cartas de Campo activas (ej. Catedral Carmesí: +2)
  int _calculateBoardDamageBonus() {
    int bonus = 0;
    for (final card in _playerBoard) {
      if (card == null) continue;
      final lowerName = card.name.toLowerCase();
      final lowerAbility = card.ability.toLowerCase();
      if (card.id == 'catedral_carmesi' ||
          lowerName.contains('catedral carmes') ||
          (lowerAbility.contains('aumenta') && lowerAbility.contains('daño'))) {
        bonus += card.value > 0 ? card.value : 2;
      }
    }
    return bonus;
  }

  /// Calcula el bono de poder de Bosque Lunar (+1 a cartas tipo Maga / Magia),
  /// ya sea por hechizo jugado o por carta activa en el tablero.
  int _calculateBosqueLunarBonus() {
    int bonus = _bosqueLunarSpellBonus;
    for (final card in _playerBoard) {
      if (card == null) continue;
      final lowerName = card.name.toLowerCase();
      final lowerAbility = card.ability.toLowerCase();
      if (card.id == 'bosque_lunar' ||
          lowerName.contains('bosque lunar') ||
          lowerAbility.contains('tipo maga')) {
        bonus += 1;
      }
    }
    return bonus;
  }

  /// Determina si una carta recibe el bono de Bosque Lunar (tipo Maga, Magia o Luz/Oscuridad)
  int _getMagaBonusForCard(CardModel card) {
    final lunarBonus = _calculateBosqueLunarBonus();
    if (lunarBonus == 0) return 0;

    final lowerName = card.name.toLowerCase();
    final lowerAbility = card.ability.toLowerCase();
    final lowerAffinity = card.affinity.toLowerCase();
    if (lowerName.contains('maga') ||
        lowerAbility.contains('maga') ||
        lowerAffinity.contains('magia') ||
        lowerAffinity.contains('luz') ||
        lowerAffinity.contains('oscur')) {
      return lunarBonus;
    }
    return 0;
  }

  /// Calcula el bono de energía por turno otorgado por estructuras activas (ej. Catedral Sombría: +1)
  int _calculateBoardEnergyBonus() {
    int bonus = 0;
    for (final card in _playerBoard) {
      if (card == null) continue;
      final lowerName = card.name.toLowerCase();
      final lowerAbility = card.ability.toLowerCase();
      if (card.id == 'catedral_sombria' ||
          lowerName.contains('catedral sombr') ||
          lowerAbility.contains('energía por turno')) {
        bonus += 1;
      }
    }
    return bonus;
  }

  /// Permite arrastrar y jugar una carta en 1 de los 4 espacios del tablero del jugador (0 a 3).
  ///
  /// Ejecuta:
  /// 1. Validación de turno, presencia en mano, energía suficiente y disponibilidad de casilla.
  /// 2. Deducción del costo de energía (⚡).
  /// 3. Si es Tropa/Estructura/Campo, la posiciona con su HP en la casilla elegida.
  /// 4. Resuelve habilidades especiales (Rey Espectral, Catedral Carmesí, Catedral Sombría, Veneno)
  ///    y efectos base (Ataque, Defensa, Curación).
  /// 5. Ciclado estilo Clash Royale hacia la cola del mazo y robo de la carta siguiente.
  bool playCardToSlot(CardModel card, int slotIndex) {
    if (!_hand.contains(card)) return false;
    if (!canPlaceCardAtSlot(card, slotIndex)) return false;

    _isActionResolving = true;

    // Descontar costo de energía
    _currentEnergy -= card.energyCost;

    // Bono de daño activo antes de evaluar la carta
    final currentDmgBonus = damageBonus;

    // Si es carta permanente en mesa, se posiciona en la casilla con su vida de tablero
    if (isPermanentBoardCard(card)) {
      _playerBoard[slotIndex] = card;
      _playerBoardHp[slotIndex] = card.health > 0 ? card.health : 4;
      _playerUnitAttacked[slotIndex] = false;
    } else if (card.category == CardCategory.objeto &&
        _playerBoard[slotIndex] != null &&
        _playerBoard[slotIndex]!.category == CardCategory.tropa) {
      // Los objetos (como Rosa Eterna) se equipan a la tropa aliada en esa casilla
      // y permanecen en campo mientras esa tropa siga viva.
      _equippedObjects[slotIndex] = card;
    }

    // Identificar habilidades especiales por id, nombre o texto de habilidad
    final lowerId = card.id.toLowerCase();
    final lowerName = card.name.toLowerCase();
    final lowerAbility = card.ability.toLowerCase();

    if (lowerId == 'rey_espectral' ||
        lowerName.contains('rey espectral') ||
        (lowerAbility.contains('invoca') && lowerAbility.contains('espectro'))) {
      // HABILIDAD: Invoca un Espectro Aliado (2 ATK / 2 HP) en otra casilla libre
      final freeSlot = _playerBoard.indexWhere((slot) => slot == null);
      if (freeSlot != -1) {
        _playerBoard[freeSlot] = CardModel(
          id: 'espectro_aliado_${_turnsCompleted}_$freeSlot',
          name: 'Espectro Aliado',
          energyCost: 1,
          attack: 2,
          health: 2,
          value: 2,
          category: CardCategory.tropa,
          type: CardType.attack,
          affinity: 'Oscura',
          ability: 'Invocado por el Rey Espectral.',
          imageUrl: 'assets/Cartas/Guardia_Espectral.jpg',
        );
        _playerBoardHp[freeSlot] = 2;
        _lastBattleLog = '👑 Rey Espectral invocó un Espectro Aliado en el tablero';
      } else {
        // Si el tablero está lleno, golpea directo con su ataque
        final dmg = max(1, card.attack) + currentDmgBonus;
        _applyDamageToEnemyHero(dmg);
        _lastBattleLog = '👑 Rey Espectral atacó directamente (-$dmg HP)';
      }
    } else if (lowerId == 'catedral_carmesi' ||
        lowerName.contains('catedral carmes') ||
        (lowerAbility.contains('aumenta') && lowerAbility.contains('daño'))) {
      // HABILIDAD CAMPO: Aumenta en +2 el daño de ataques y efectos mientras siga en mesa
      _lastBattleLog = '⛪ Catedral Carmesí activa: +$damageBonus de daño';
    } else if (lowerId == 'bosque_lunar' ||
        lowerName.contains('bosque lunar') ||
        lowerAbility.contains('tipo maga')) {
      // HABILIDAD HECHIZO/CAMPO: Todas las cartas de tipo Maga/Magia ganan +1 de poder
      if (!isPermanentBoardCard(card)) {
        _bosqueLunarSpellBonus += 1;
      }
      _lastBattleLog = '🌙 Bosque Lunar activo: +$magaPowerBonus poder a cartas Maga/Magia';
    } else if (lowerId == 'catedral_sombria' ||
        lowerName.contains('catedral sombr') ||
        lowerAbility.contains('energía por turno')) {
      // HABILIDAD ESTRUCTURA: Otorga +1 de energía por turno (y +1 inmediata al entrar)
      _currentEnergy += 1;
      _lastBattleLog = '🏰 Catedral Sombría: +1⚡ inmediata y +1⚡ cada turno';
    } else if (lowerId == 'veneno_de_la_muerte' ||
        lowerName.contains('veneno') ||
        lowerAbility.contains('veneno')) {
      // HABILIDAD VENENO: Daño inmediato + 2 turnos de veneno residual (2 de daño/turno)
      final initialDmg = (card.value > 0 ? card.value : 2) + currentDmgBonus;
      _applyDamageToEnemyHero(initialDmg);
      _enemyPoisonTurns += 2;
      _enemyPoisonDamage = 2;
      _lastBattleLog = '☠️ Veneno de la Muerte: -$initialDmg HP y veneno (${_enemyPoisonTurns}t)';
    } else {
      // Efectos base de ataque, defensa o curación (incluyendo bono de Bosque Lunar si aplica)
      final magaBonus = _getMagaBonusForCard(card);
      switch (card.type) {
        case CardType.attack:
          final totalDamage = card.value + currentDmgBonus + magaBonus;
          _applyDamageToEnemyHero(totalDamage);
          _lastBattleLog = '⚔️ ${card.name} infligió $totalDamage de daño';
          break;
        case CardType.defense:
          final totalShield = card.value + magaBonus;
          _playerShield += totalShield;
          _lastBattleLog = '🛡️ ${card.name} otorgó +$totalShield de escudo';
          break;
        case CardType.heal:
          // La vida del jugador nunca excede el máximo permitido (30 HP)
          final totalHeal = card.value + magaBonus;
          _playerHp = min(maxPlayerHp, _playerHp + totalHeal);
          _lastBattleLog = '💖 ${card.name} restauró +$totalHeal HP';
          break;
        case CardType.special:
          if (card.value > 0) {
            final totalDamage = card.value + currentDmgBonus;
            _applyDamageToEnemyHero(totalDamage);
            _lastBattleLog = '✨ ${card.name} activado (-$totalDamage HP)';
          }
          break;
      }
    }

    // CICLADO CLASH ROYALE:
    // Al jugar la carta, se remueve de la mano y se manda al final del mazo (cola).
    // Inmediatamente entra la siguiente carta disponible al slot libre de mano.
    _hand.remove(card);
    _deck.add(card); // Pasa al final del ciclo continuo

    if (_deck.isNotEmpty) {
      _hand.add(_deck.removeAt(0)); // Entra la siguiente carta de la cola
    }

    _refreshEnemyIntentText();
    _checkBattleEnd();

    _isActionResolving = false;
    notifyListeners();
    return true;
  }

  /// Método compatible por si se juega una carta sin arrastrar manualmente (ej. en pruebas).
  /// Busca un espacio libre si es permanente, o usa la casilla 0 si es consumible.
  bool playCard(CardModel card) {
    int targetSlot = 0;
    if (isPermanentBoardCard(card)) {
      targetSlot = _playerBoard.indexWhere((slot) => slot == null);
      if (targetSlot == -1) return false;
    }
    return playCardToSlot(card, targetSlot);
  }

  /// Aplica daño al jefe enemigo absorbiendo primero su escudo activo
  void _applyDamageToEnemyHero(int damage) {
    int remaining = max(0, damage);
    if (_enemyShield > 0) {
      final absorbed = min(_enemyShield, remaining);
      _enemyShield -= absorbed;
      remaining -= absorbed;
    }
    if (remaining > 0) {
      _enemyHp = max(0, _enemyHp - remaining);
    }
  }

  /// Aplica daño a una casilla del jugador: si hay tropa/estructura viva, absorbe primero el golpe.
  /// El daño sobrante o de un carril vacío impacta en el escudo y luego en la vida del jugador.
  void _applyDamageToPlayerLane(int slotIndex, int damage, {String? attackerName}) {
    int remaining = max(0, damage);
    int shieldAbsorbed = 0;
    int hpLost = 0;

    if (slotIndex >= 0 && slotIndex < boardSlotsCount && _playerBoard[slotIndex] != null) {
      final defenderCard = _playerBoard[slotIndex]!;
      final unitHp = _playerBoardHp[slotIndex];
      final absorbedByUnit = min(unitHp, remaining);
      _playerBoardHp[slotIndex] -= absorbedByUnit;
      remaining -= absorbedByUnit;

      if (_playerBoardHp[slotIndex] <= 0) {
        _playerBoard[slotIndex] = null;
        _playerBoardHp[slotIndex] = 0;
        _equippedObjects[slotIndex] = null; // El objeto equipado cae junto con su tropa
        _playerUnitAttacked[slotIndex] = false;

        final killer = attackerName ?? _currentLevel.enemyName;
        _lastUnitFallenMessage = '💀 Tu ${defenderCard.name} fue destruido por $killer';
        _lastBattleLog = _lastUnitFallenMessage!;
      }
    }

    if (remaining > 0 && _playerShield > 0) {
      shieldAbsorbed = min(_playerShield, remaining);
      _playerShield -= shieldAbsorbed;
      remaining -= shieldAbsorbed;
    }

    if (remaining > 0) {
      hpLost = min(_playerHp, remaining);
      _playerHp = max(0, _playerHp - remaining);
    }

    if (_lastUnitFallenMessage == null && attackerName != null) {
      if (hpLost > 0) {
        _lastBattleLog = '⚔️ $attackerName te infligió -$hpLost HP';
      } else if (shieldAbsorbed > 0) {
        _lastBattleLog = '🛡️ Tu escudo absorbió $shieldAbsorbed de daño de $attackerName';
      }
    }
  }

  /// Permite que una tropa aliada en [attackerSlot] ataque manualmente a una carta enemiga en [targetSlot].
  bool attackEnemySlotWithUnit(int attackerSlot, int targetSlot) {
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return false;
    if (attackerSlot < 0 || attackerSlot >= boardSlotsCount) return false;
    if (targetSlot < 0 || targetSlot >= boardSlotsCount) return false;

    final attacker = _playerBoard[attackerSlot];
    final target = _enemyBoard[targetSlot];
    if (attacker == null || attacker.attack <= 0 || _playerUnitAttacked[attackerSlot]) return false;
    if (target == null) return false;

    final totalDamage = attacker.attack + damageBonus;
    _playerUnitAttacked[attackerSlot] = true;
    _enemyBoardHp[targetSlot] -= totalDamage;

    if (_enemyBoardHp[targetSlot] <= 0) {
      _enemyBoard[targetSlot] = null;
      _enemyBoardHp[targetSlot] = 0;
      _lastBattleLog = '⚔️ ${attacker.name} destruyó a ${target.name} (-$totalDamage)';
    } else {
      _lastBattleLog = '⚔️ ${attacker.name} golpeó a ${target.name} (-$totalDamage HP)';
    }

    _checkBattleEnd();
    notifyListeners();
    return true;
  }

  /// Permite que una tropa aliada en [attackerSlot] ataque directamente al jefe enemigo.
  bool attackEnemyHeroWithUnit(int attackerSlot) {
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return false;
    if (attackerSlot < 0 || attackerSlot >= boardSlotsCount) return false;

    final attacker = _playerBoard[attackerSlot];
    if (attacker == null || attacker.attack <= 0 || _playerUnitAttacked[attackerSlot]) return false;

    final totalDamage = attacker.attack + damageBonus;
    _playerUnitAttacked[attackerSlot] = true;
    _applyDamageToEnemyHero(totalDamage);
    _lastBattleLog = '⚔️ ${attacker.name} atacó al jefe (-$totalDamage HP)';

    _checkBattleEnd();
    notifyListeners();
    return true;
  }

  // ============================================================
  // TURNO DEL ENEMIGO (COMBATE POR CARRILES + IA CON CARTAS REALES)
  // ============================================================

  /// Ejecuta el cierre de turno y la fase de combate:
  /// 1. Tropas vivas del jugador atacan su carril correspondiente (unidad rival o jefe enemigo).
  /// 2. Si el enemigo está envenenado, sufre daño residual de veneno.
  /// 3. La IA juega su carta real planeada en una de sus 4 casillas y ejecuta su efecto.
  /// 4. Las tropas enemigas previas en el tablero atacan sus carriles aliados.
  Future<void> endPlayerTurn() async {
    if (isGameOver || !_isPlayerTurn || _isActionResolving) return;

    _isActionResolving = true;
    _isPlayerTurn = false;
    _turnsCompleted++;

    // FASE 1: Combate automático de tropas aliadas que no atacaron manualmente este turno
    final currentDmgBonus = damageBonus;
    for (int i = 0; i < boardSlotsCount; i++) {
      final unit = _playerBoard[i];
      if (unit == null || unit.attack <= 0 || _playerUnitAttacked[i]) continue;

      final laneAttack = unit.attack + currentDmgBonus;
      if (_enemyBoard[i] != null) {
        _enemyBoardHp[i] -= laneAttack;
        if (_enemyBoardHp[i] <= 0) {
          _enemyBoard[i] = null;
          _enemyBoardHp[i] = 0;
        }
      } else {
        _applyDamageToEnemyHero(laneAttack);
      }
    }

    // FASE 2: Resolución de veneno sobre el enemigo (ignora escudo)
    if (_enemyPoisonTurns > 0 && _enemyHp > 0) {
      _enemyHp = max(0, _enemyHp - _enemyPoisonDamage);
      _enemyPoisonTurns--;
    }

    _checkBattleEnd();
    notifyListeners();

    if (isGameOver) {
      _isActionResolving = false;
      notifyListeners();
      return;
    }

    // Pausa visual breve para observar el ataque aliado y turno de la IA
    await Future.delayed(const Duration(milliseconds: 900));

    // Al iniciar el turno de la IA se reinicia su escudo del turno anterior
    _enemyShield = 0;

    // FASE 3: La IA juega su carta real planeada (o Rosa Eterna si está <= 30% HP)
    final enemyCard = _chooseNextEnemyCard(usePlannedIfValid: true);
    _lastEnemyPlayedCard = enemyCard;
    int chosenSlot = _chooseBestEnemySlot(enemyCard);

    if (enemyCard.type == CardType.heal) {
      // Curación del enemigo (una sola vez bajo 30% HP) y se muestra en su casilla
      _enemyBoard[chosenSlot] = enemyCard;
      _enemyBoardHp[chosenSlot] = 0;
      _enemyHp = min(_currentLevel.enemyMaxHealth, _enemyHp + enemyCard.value);
      _enemyHasHealedOnce = true;
      _lastBattleLog = '💖 ${_currentLevel.enemyName} jugó ${enemyCard.name} (+${enemyCard.value} HP)';
    } else if (enemyCard.type == CardType.defense) {
      // Estructura defensiva en el carril elegido + escudo al jefe
      _enemyShield += enemyCard.value;
      _enemyBoard[chosenSlot] = enemyCard;
      _enemyBoardHp[chosenSlot] = enemyCard.health > 0 ? enemyCard.health : 4;
      _lastBattleLog = '🛡️ ${_currentLevel.enemyName} levantó ${enemyCard.name} (+${enemyCard.value} escudo)';
    } else {
      // Carta ofensiva de la IA (Tropa o Efecto): siempre se muestra en su casilla del tablero
      _enemyBoard[chosenSlot] = enemyCard;
      if (isPermanentBoardCard(enemyCard)) {
        _enemyBoardHp[chosenSlot] = enemyCard.health > 0 ? enemyCard.health : 2;
        _applyDamageToPlayerLane(chosenSlot, enemyCard.value, attackerName: enemyCard.name);
      } else {
        _enemyBoardHp[chosenSlot] = 0;
        // Hechizo directo (ej. Fuego Infernal) impacta directo sobre escudo/vida del jugador
        _applyDamageToPlayerLane(-1, enemyCard.value, attackerName: enemyCard.name);
      }
    }

    // FASE 4: Tropas enemigas ya presentes en otros carriles atacan su carril correspondiente
    for (int i = 0; i < boardSlotsCount; i++) {
      if (i == chosenSlot && isPermanentBoardCard(enemyCard)) continue; // Recién jugada ya actuó al entrar
      final eUnit = _enemyBoard[i];
      if (eUnit != null && eUnit.attack > 0 && !isGameOver) {
        _applyDamageToPlayerLane(i, eUnit.attack, attackerName: eUnit.name);
      }
    }

    _checkBattleEnd();

    if (!isGameOver) {
      _startPlayerTurn();
    } else {
      _isActionResolving = false;
      notifyListeners();
    }
  }

  /// Selecciona la mejor casilla en el tablero enemigo (prioriza bloquear tropas del jugador)
  int _chooseBestEnemySlot(CardModel card) {
    // Si es permanente, intenta colocarse frente a una tropa aliada en un carril libre
    for (int i = 0; i < boardSlotsCount; i++) {
      if (_enemyBoard[i] == null && _playerBoard[i] != null) {
        return i;
      }
    }
    // Si no, primer espacio vacío
    final emptySlot = _enemyBoard.indexWhere((slot) => slot == null);
    if (emptySlot != -1) return emptySlot;

    // Si todos están llenos, rota según el turno
    return _turnsCompleted % boardSlotsCount;
  }

  /// Determina la próxima carta del mazo real del enemigo
  CardModel _chooseNextEnemyCard({bool usePlannedIfValid = false}) {
    final enemyHpThreshold = (_currentLevel.enemyMaxHealth * 0.30).ceil();
    if (_enemyHp <= enemyHpThreshold && !_enemyHasHealedOnce) {
      return const CardModel(
        id: 'e_rosa_eterna',
        name: 'Rosa Eterna',
        energyCost: 1,
        value: 4,
        category: CardCategory.objeto,
        type: CardType.heal,
        affinity: 'Magia natural',
        ability: 'Restaura 4 puntos de vida al enemigo.',
        imageUrl: 'assets/Cartas/Rosa_Eterna.png',
      );
    }

    if (usePlannedIfValid && _plannedEnemyCard != null && _plannedEnemyCard!.type != CardType.heal) {
      return _plannedEnemyCard!;
    }

    if (_enemyDeck.isNotEmpty) {
      return _enemyDeck[_random.nextInt(_enemyDeck.length)];
    }

    return CardModel(
      id: 'e_atk_fallback',
      name: 'Embate Sombrío',
      energyCost: 1,
      attack: 1,
      health: 2,
      value: _currentLevel.enemyDamage,
      category: CardCategory.tropa,
      type: CardType.attack,
      imageUrl: 'assets/Cartas/Guardia_Espectral.jpg',
    );
  }

  /// Al iniciar cada turno del jugador:
  /// - Su escudo vuelve a cero
  /// - Su energía se recarga al máximo efectivo (3 base + bonos de Catedral Sombría)
  /// - La mano mantiene sus 4 cartas activas en ciclo
  void _startPlayerTurn() {
    _isPlayerTurn = true;
    _playerShield = 0;
    for (int i = 0; i < boardSlotsCount; i++) {
      _playerUnitAttacked[i] = false;
    }
    _currentEnergy = effectiveMaxEnergy;
    _drawCardsUntilFull();
    _plannedEnemyCard = _chooseNextEnemyCard();
    _refreshEnemyIntentText();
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
    _deck.shuffle(_random);
  }

  /// Actualiza el texto visible de la intención del enemigo SIN revelar el nombre exacto de su carta
  void _refreshEnemyIntentText() {
    final next = _plannedEnemyCard ?? _chooseNextEnemyCard();
    _plannedEnemyCard = next;

    if (next.type == CardType.heal) {
      _enemyIntent = '💖 Curación en camino';
    } else if (next.type == CardType.defense) {
      _enemyIntent = '🛡️ Defensa en camino';
    } else {
      _enemyIntent = '⚔️ Ataque en camino';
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
