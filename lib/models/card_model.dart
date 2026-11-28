/// Tipo de efecto principal que ejecuta la carta al ser jugada
enum CardType {
  attack,  // Inflige daño a los puntos de vida del enemigo
  defense, // Proporciona escudo temporal al jugador para absorber daño
  heal,    // Restaura puntos de vida al jugador (hasta el maximo de 30)
  special, // Efectos especiales (ej. robo de cartas)
}

/// Modelo de datos que representa una carta dentro de Card Quest (Seccion 6 del documento)
class CardModel {
  /// Identificador unico de instancia de la carta
  final String id;

  /// Nombre visible de la carta (ej. 'Golpe', 'Escudo', 'Pocion', 'Fuego')
  final String name;

  /// Costo de energia por turno para poder jugarla
  final int energyCost;

  /// Valor del efecto: cantidad de daño, escudo o curacion
  final int value;

  /// Tipo de carta (ataque, defensa, curacion o especial)
  final CardType type;

  /// Descripcion detallada del efecto segun las reglas del documento
  final String description;

  /// URL de imagen personalizada opcional (Firebase Storage)
  final String? imageUrl;

  const CardModel({
    required this.id,
    required this.name,
    required this.energyCost,
    required this.value,
    required this.type,
    required this.description,
    this.imageUrl,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'energyCost': energyCost,
      'value': value,
      'type': type.name,
      'description': description,
      'imageUrl': imageUrl,
    };
  }

  factory CardModel.fromMap(Map<String, dynamic> map, {String? id}) {
    return CardModel(
      id: id ?? map['id'] ?? '',
      name: map['name'] ?? '',
      energyCost: (map['energyCost'] as num?)?.toInt() ?? 1,
      value: (map['value'] as num?)?.toInt() ?? 0,
      type: CardType.values.firstWhere(
        (t) => t.name == map['type'],
        orElse: () => CardType.attack,
      ),
      description: map['description'] ?? '',
      imageUrl: map['imageUrl'],
    );
  }
}
