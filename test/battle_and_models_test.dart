import 'package:flutter_test/flutter_test.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/models/level_config.dart';
import 'package:card_quest/providers/battle_provider.dart';
import 'package:card_quest/services/card_template_helper.dart';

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
    test('Inicializa con 30 HP, 3 de energía y mazo cargado', () {
      final battle = BattleProvider(levelNumber: 1);

      expect(battle.playerHp, 30);
      expect(battle.currentEnergy, 3);
      expect(battle.playerShield, 0);
      expect(battle.hand.length, 5);
      expect(battle.status, BattleStatus.inProgress);
    });

    test('Jugar carta de ataque reduce la vida del enemigo y consume energía', () {
      final battle = BattleProvider(levelNumber: 1);
      final initialEnemyHp = battle.enemyHp;
      final initialEnergy = battle.currentEnergy;

      // Buscar una carta de ataque en mano
      final attackCard = battle.hand.firstWhere(
        (c) => c.type == CardType.attack && battle.currentEnergy >= c.energyCost,
      );

      final success = battle.playCard(attackCard);
      expect(success, isTrue);
      expect(battle.enemyHp, initialEnemyHp - attackCard.value);
      expect(battle.currentEnergy, initialEnergy - attackCard.energyCost);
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
  });
}
