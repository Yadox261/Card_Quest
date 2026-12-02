import 'package:flutter/services.dart' show rootBundle;
import 'package:card_quest/models/card_model.dart';

/// Servicio de parseo robusto para 'assets/Cartas/info_cartas.txt'.
/// Separa limpiamente cada carta detectando encabezados reales y nunca líneas sueltas.
class CardTxtParserService {
  static const String txtAssetPath = 'assets/Cartas/info_cartas.txt';

  static Future<List<CardModel>> parseCardsFromAssets() async {
    try {
      final text = await rootBundle.loadString(txtAssetPath);
      return parseText(text);
    } catch (_) {
      return [];
    }
  }

  static List<CardModel> parseText(String content) {
    final List<CardModel> cards = [];
    final lines = content.split('\n');

    List<String> currentBlock = [];

    for (var rawLine in lines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      if (line.toLowerCase() == 'cartas') continue;

      // Si la línea NO empieza con '-' y no es un atributo (Tipo:, Coste:, etc.), es el inicio de una carta
      if (_isCardTitle(line)) {
        if (currentBlock.isNotEmpty) {
          final card = _parseBlock(currentBlock);
          if (card != null) cards.add(card);
          currentBlock = [];
        }
      }
      currentBlock.add(line);
    }

    if (currentBlock.isNotEmpty) {
      final card = _parseBlock(currentBlock);
      if (card != null) cards.add(card);
    }

    return cards;
  }

  static bool _isCardTitle(String line) {
    if (line.startsWith('-') || line.startsWith('*') || line.startsWith('•')) return false;
    final lower = line.toLowerCase();
    if (lower.startsWith('tipo:') ||
        lower.startsWith('coste:') ||
        lower.startsWith('ataque:') ||
        lower.startsWith('vida:') ||
        lower.startsWith('daño') ||
        lower.startsWith('habilidad:') ||
        lower.startsWith('efecto:') ||
        lower.startsWith('afinidad:') ||
        lower.startsWith('color')) {
      return false;
    }
    return true;
  }

  static CardModel? _parseBlock(List<String> lines) {
    if (lines.isEmpty) return null;
    final headerLine = lines[0];

    String name = headerLine;
    String? categoryString;

    final parenMatch = RegExp(r'^(.*?)\s*\((.*?)\)').firstMatch(headerLine);
    final dashMatch = RegExp(r'^(.*?)\s*[—–-]\s*(.*)').firstMatch(headerLine);

    if (parenMatch != null) {
      name = parenMatch.group(1)?.trim() ?? name;
      categoryString = parenMatch.group(2)?.trim();
    } else if (dashMatch != null) {
      name = dashMatch.group(1)?.trim() ?? name;
      categoryString = dashMatch.group(2)?.trim();
    }

    int energyCost = 1;
    int attack = 0;
    int health = 0;
    int value = 0;
    String affinity = 'Neutral';
    String ability = '';

    for (int i = 1; i < lines.length; i++) {
      final line = lines[i].replaceAll(RegExp(r'^[-*•]\s*'), '').trim();
      final lower = line.toLowerCase();

      if (lower.startsWith('tipo:')) {
        categoryString = line.substring(5).trim();
      } else if (lower.startsWith('coste:')) {
        energyCost = _extractFirstNumber(line) ?? energyCost;
      } else if (lower.startsWith('ataque:')) {
        attack = _extractFirstNumber(line) ?? attack;
      } else if (lower.startsWith('vida:') || lower.startsWith('daño / vida:')) {
        health = _extractFirstNumber(line) ?? health;
      } else if (lower.startsWith('habilidad:') ||
          lower.startsWith('habilidad propuesta:') ||
          lower.startsWith('efecto:')) {
        final colonIdx = line.indexOf(':');
        if (colonIdx != -1) {
          ability = line.substring(colonIdx + 1).trim();
          value = _extractFirstNumber(ability) ?? value;
        }
      } else if (lower.startsWith('afinidad:')) {
        final colonIdx = line.indexOf(':');
        if (colonIdx != -1) {
          affinity = line.substring(colonIdx + 1).trim();
        }
      }
    }

    if (value == 0) {
      value = attack > 0 ? attack : (health > 0 ? health : 2);
    }

    final category = _resolveCategory(categoryString);
    final type = _resolveType(category, ability);
    final id = _generateSlug(name);

    return CardModel(
      id: id,
      name: name,
      energyCost: energyCost,
      attack: attack,
      health: health,
      value: value,
      category: category,
      type: type,
      affinity: affinity,
      ability: ability.isNotEmpty ? ability : 'Sin efecto detallado',
    );
  }

  static int? _extractFirstNumber(String text) {
    final match = RegExp(r'\d+').firstMatch(text);
    if (match != null) return int.tryParse(match.group(0)!);
    return null;
  }

  static CardCategory _resolveCategory(String? catStr) {
    if (catStr == null) return CardCategory.tropa;
    final lower = catStr.toLowerCase();
    if (lower.contains('echizo') || lower.contains('hechizo')) return CardCategory.hechizo;
    if (lower.contains('objeto')) return CardCategory.objeto;
    if (lower.contains('estructura')) return CardCategory.estructura;
    if (lower.contains('efecto')) return CardCategory.efecto;
    if (lower.contains('campo')) return CardCategory.campo;
    return CardCategory.tropa;
  }

  static CardType _resolveType(CardCategory category, String ability) {
    final lower = ability.toLowerCase();
    if (lower.contains('restaura') || lower.contains('cura') || lower.contains('vida a tu')) {
      return CardType.heal;
    }
    if (lower.contains('escudo') || lower.contains('defensa')) {
      return CardType.defense;
    }
    if (category == CardCategory.campo ||
        lower.contains('invoca') ||
        lower.contains('energía') ||
        lower.contains('tipo maga')) {
      return CardType.special;
    }
    return CardType.attack;
  }

  static String _generateSlug(String text) {
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[áàäâ]'), 'a')
        .replaceAll(RegExp(r'[éèëê]'), 'e')
        .replaceAll(RegExp(r'[íìïî]'), 'i')
        .replaceAll(RegExp(r'[óòöô]'), 'o')
        .replaceAll(RegExp(r'[úùüû]'), 'u')
        .replaceAll(RegExp(r'ñ'), 'n')
        .replaceAll(RegExp(r'[^a-z0-9]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }
}
