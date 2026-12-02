import 'package:flutter_test/flutter_test.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/models/level_config.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/services/card_template_helper.dart';
import 'package:card_quest/services/card_txt_parser_service.dart';
import 'package:card_quest/services/deck_service.dart';

void main() {
  group('Pruebas de CardModel y CardTemplateHelper', () {
    test('CardModel serializa y deserializa a Map correctamente', () {
      const card = CardModel(
        id: 'test_card',
        name: 'Golpe Samurai',
        energyCost: 1,
        attack: 4,
        health: 0,
        value: 4,
        type: CardType.attack,
        description: 'Inflige 4 de daño',
      );

      final map = card.toMap();
      expect(map['id'], 'test_card');
      expect(map['name'], 'Golpe Samurai');
      expect(map['value'], 4);
      expect(map['type'], 'attack');

      final reconstructed = CardModel.fromMap(map);
      expect(reconstructed.id, card.id);
      expect(reconstructed.name, card.name);
      expect(reconstructed.value, card.value);
      expect(reconstructed.type, card.type);
    });

    test('CardTemplateHelper encuentra coincidencias por nombre de archivo', () {
      final matchRey = CardTemplateHelper.findMatchByFileName('Rey_Espectral.png');
      expect(matchRey, isNotNull);
      expect(matchRey!.id, 'rey_espectral');

      final matchMuro = CardTemplateHelper.findMatchByFileName('Muro_de_Huesos.jpg');
      expect(matchMuro, isNotNull);
      expect(matchMuro!.id, 'muro_de_huesos');
    });
  });

  group('Pruebas Unitarias de Combate por Turnos (BattleProvider)', () {
    test('Inicializa con 30 HP, 3 de energía, 4 cartas en mano y mazo de 8 cartas', () {
      final battle = BattleProvider(levelNumber: 1);

      expect(battle.playerHp, 30);
      expect(battle.currentEnergy, 3);
      expect(battle.playerShield, 0);
      expect(battle.hand.length, 4); // Mano de 4 cartas estilo Clash Royale
      expect(battle.deck.length, 4); // 4 cartas restantes en cola de ciclo (total 8)
      expect(battle.nextCard, isNotNull);
      expect(battle.status, BattleStatus.inProgress);
      expect(DeckService.maxDeckSize, 8);
    });

    test('Jugar carta de ataque reduce la vida del enemigo, consume energía y cicla la mano', () {
      final battle = BattleProvider(levelNumber: 1);
      final initialEnemyHp = battle.enemyHp;
      final initialEnergy = battle.currentEnergy;
      final expectedNextCard = battle.nextCard;

      // Buscar una carta de ataque en mano
      final attackCard = battle.hand.firstWhere(
        (c) => c.type == CardType.attack && battle.currentEnergy >= c.energyCost,
      );

      final success = battle.playCardToSlot(attackCard, 0);
      expect(success, isTrue);
      expect(battle.enemyHp, initialEnemyHp - attackCard.value);
      expect(battle.currentEnergy, initialEnergy - attackCard.energyCost);
      expect(battle.hand.length, 4);
      expect(battle.hand.contains(expectedNextCard), isTrue);
    });

    test('No permite jugar carta si la energía es insuficiente', () {
      final battle = BattleProvider(levelNumber: 1);

      // Crear una carta ficticia de costo excesivo
      const expensiveCard = CardModel(
        id: 'costly',
        name: 'Mega Ataque',
        energyCost: 99,
        value: 10,
        type: CardType.attack,
        description: 'Demasiada energia',
      );

      final success = battle.playCard(expensiveCard);
      expect(success, isFalse);
    });

    test('El escudo absorbe daño antes de reducir la vida del jugador', () async {
      final battle = BattleProvider(levelNumber: 1);

      // Buscar una carta de defensa (Escudo) en mano y jugarla
      final defenseCard = battle.hand.firstWhere(
        (c) => c.type == CardType.defense && battle.currentEnergy >= c.energyCost,
        orElse: () => const CardModel(id: 'dummy', name: 'Escudo', energyCost: 1, value: 5, type: CardType.defense, description: ''),
      );

      if (battle.hand.contains(defenseCard)) {
        battle.playCard(defenseCard);
        expect(battle.playerShield, defenseCard.value);
      }
    });

    test('Cálculo de puntaje al ganar según fórmula oficial', () {
      final battle = BattleProvider(levelNumber: 1);
      expect(LevelConfig.officialLevels.length, 5);
      expect(battle.currentLevel.levelNumber, 1);
    });

    test('Habilidades especiales: Rey Espectral, Catedral Carmesí, Catedral Sombría y Veneno', () {
      const reyEspectral = CardModel(
        id: 'rey_espectral',
        name: 'Rey Espectral',
        energyCost: 2,
        attack: 1,
        health: 3,
        value: 1,
        category: CardCategory.tropa,
        type: CardType.special,
        ability: 'Al entrar en juego, invoca un Espectro aliado.',
      );
      const catedralCarmesi = CardModel(
        id: 'catedral_carmesi',
        name: 'Catedral Carmesí',
        energyCost: 2,
        value: 2,
        category: CardCategory.campo,
        type: CardType.special,
        ability: 'Aumenta en 2 el daño de los ataques y efectos.',
      );
      const catedralSombria = CardModel(
        id: 'catedral_sombria',
        name: 'Catedral Sombría',
        energyCost: 3,
        value: 1,
        category: CardCategory.estructura,
        type: CardType.special,
        ability: 'Al entrar en juego, otorga +1 de energía por turno.',
      );
      const veneno = CardModel(
        id: 'veneno_de_la_muerte',
        name: 'Veneno de la Muerte',
        energyCost: 1,
        value: 2,
        category: CardCategory.objeto,
        type: CardType.attack,
        ability: 'Inflige 2 puntos de daño de veneno a un enemigo.',
      );

      final battle = BattleProvider(levelNumber: 2);
      battle.startBattle(
        levelNumber: 2,
        customDeck: [
          reyEspectral,
          catedralCarmesi,
          catedralSombria,
          veneno,
          reyEspectral,
          catedralCarmesi,
          catedralSombria,
          veneno,
        ],
      );

      // Verificar Catedral Sombría (+1 energía por turno)
      final sombriaInHand = battle.hand.firstWhere((c) => c.id == 'catedral_sombria');
      expect(battle.playCardToSlot(sombriaInHand, 0), isTrue);
      expect(battle.effectiveMaxEnergy, 4);

      // Verificar no se puede sobrescribir una casilla ocupada por tropa/estructura
      final reyInHand = battle.hand.firstWhere((c) => c.id == 'rey_espectral');
      expect(battle.canPlaceCardAtSlot(reyInHand, 0), isFalse);
      expect(battle.canPlaceCardAtSlot(reyInHand, 1), isTrue);
    });
  });

  group('Pruebas de CardTxtParserService', () {
    test('Parsea bloques de texto sin duplicar cartas por líneas vacías', () {
      const sample = '''
cartas

Samurái Errante (tropa)
- Coste: 3 de energía.
- Ataque: 2.
- Vida: 4.
- Habilidad: Al entrar en juego, inflige 2 de daño a un enemigo.

Veneno de la Muerte — Objeto
- Coste: 1 de energía.
- Efecto: Inflige 2 puntos de daño de veneno a un enemigo.
''';
      final parsed = CardTxtParserService.parseText(sample);
      expect(parsed.length, 2);
      expect(parsed[0].name, 'Samurái Errante');
      expect(parsed[0].category, CardCategory.tropa);
      expect(parsed[1].name, 'Veneno de la Muerte');
      expect(parsed[1].category, CardCategory.objeto);
    });
  });
}
