/// Tipo de carta según info_cartas.txt
enum CardCategory {
  tropa,      // Tropa
  objeto,     // Objeto (se equipa a tropas)
  estructura, // Estructura
  efecto,     // Efecto
  campo,      // Campo
  hechizo,    // Hechizo / echizo instantáneo (no se equipa a tropas)
}

/// Tipo de efecto principal en combate
enum CardType {
  attack,  // Inflige daño a los puntos de vida del enemigo
  defense, // Proporciona escudo temporal al jugador para absorber daño
  heal,    // Restaura puntos de vida al jugador (hasta el maximo de 30)
  special, // Efectos especiales (ej. robo de cartas, campo, invocacion)
}

/// Modelo de datos completo para una carta dentro de Card Quest
class CardModel {
  final String id;
  final String name;
  final int energyCost;
  final int attack;
  final int health;
  final int value; // Valor de efecto (daño/escudo/cura)
  final CardCategory category;
  final CardType type;
  final String affinity; // 'Oscura', 'Magia natural', 'Fuego', etc.
  final String ability;  // Descripción de la habilidad o efecto
  String get description => ability;
  final String? imageUrl; // URL en Supabase Storage o asset local

  const CardModel({
    required this.id,
    required this.name,
    required this.energyCost,
    this.attack = 0,
    this.health = 0,
    required this.value,
    this.category = CardCategory.tropa,
    required this.type,
    this.affinity = 'Neutral',
    String? ability,
    String? description,
    this.imageUrl,
  }) : ability = ability ?? description ?? '';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'energyCost': energyCost,
      'attack': attack,
      'health': health,
      'value': value,
      'category': category.name,
      'type': type.name,
      'affinity': affinity,
      'ability': ability,
      'imageUrl': imageUrl,
    };
  }

  factory CardModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return CardModel(
      id: id ?? map['id'] ?? '',
      name: map['name'] ?? '',
      energyCost: (map['energyCost'] as num?)?.toInt() ?? 1,
      attack: (map['attack'] as num?)?.toInt() ?? 0,
      health: (map['health'] as num?)?.toInt() ?? 0,
      value: (map['value'] as num?)?.toInt() ?? 0,
      category: CardCategory.values.firstWhere(
        (c) => c.name == map['category'],
        orElse: () => CardCategory.tropa,
      ),
      type: CardType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => CardType.attack,
      ),
      affinity: map['affinity'] ?? 'Neutral',
      ability: map['ability'] ?? map['description'] ?? '',
      imageUrl: map['imageUrl'],
    );
  }

  CardModel copyWith({
    String? id,
    String? name,
    int? energyCost,
    int? attack,
    int? health,
    int? value,
    CardCategory? category,
    CardType? type,
    String? affinity,
    String? ability,
    String? imageUrl,
  }) {
    return CardModel(
      id: id ?? this.id,
      name: name ?? this.name,
      energyCost: energyCost ?? this.energyCost,
      attack: attack ?? this.attack,
      health: health ?? this.health,
      value: value ?? this.value,
      category: category ?? this.category,
      type: type ?? this.type,
      affinity: affinity ?? this.affinity,
      ability: ability ?? this.ability,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}
