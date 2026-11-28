import 'package:card_quest/models/card_model.dart';

/// Helper con todas las cartas de assets/Cartas/info_cartas.txt
/// alojadas en Supabase Storage para que cualquier nuevo usuario
/// las descargue y visualice inmediatamente desde la nube.
class CardTemplateHelper {
  static const String _storageBase =
      'https://dirrukikqbxazogsuxpt.supabase.co/storage/v1/object/public/imagenes/cards';

  static final List<CardModel> defaultTemplates = [
    const CardModel(
      id: 'samurai_errante',
      name: 'Samurái Errante',
      energyCost: 3,
      attack: 2,
      health: 4,
      value: 2,
      category: CardCategory.tropa,
      type: CardType.attack,
      affinity: 'Neutral',
      ability: 'Al entrar en juego, inflige 2 de daño a un enemigo.',
      imageUrl: '$_storageBase/samurai_errante.png',
    ),
    const CardModel(
      id: 'rey_espectral',
      name: 'Rey Espectral',
      energyCost: 2,
      attack: 1,
      health: 3,
      value: 1,
      category: CardCategory.tropa,
      type: CardType.special,
      affinity: 'Oscura',
      ability: 'Al entrar en juego, invoca un Espectro aliado.',
      imageUrl: '$_storageBase/rey_espectral.png',
    ),
    const CardModel(
      id: 'rosa_eterna',
      name: 'Rosa Eterna',
      energyCost: 1,
      attack: 0,
      health: 0,
      value: 3,
      category: CardCategory.objeto,
      type: CardType.heal,
      affinity: 'Magia natural',
      ability: 'Restaura 3 puntos de vida a tu héroe.',
      imageUrl: '$_storageBase/rosa_eterna.png',
    ),
    const CardModel(
      id: 'guardia_espectral',
      name: 'Guardia Espectral',
      energyCost: 1,
      attack: 1,
      health: 1,
      value: 4,
      category: CardCategory.tropa,
      type: CardType.attack,
      affinity: 'Oscura',
      ability: 'Al entrar en juego, hace 4 de daño al enemigo.',
      imageUrl: '$_storageBase/guardia_espectral.jpg',
    ),
    const CardModel(
      id: 'muro_de_huesos',
      name: 'Muro de Huesos',
      energyCost: 1,
      attack: 0,
      health: 5,
      value: 5,
      category: CardCategory.estructura,
      type: CardType.defense,
      affinity: 'Oscura',
      ability: 'Añade 5 de escudo al jugador.',
      imageUrl: '$_storageBase/muro_de_huesos.jpg',
    ),
    const CardModel(
      id: 'fuego_infernal',
      name: 'Fuego Infernal',
      energyCost: 2,
      attack: 0,
      health: 0,
      value: 7,
      category: CardCategory.efecto,
      type: CardType.attack,
      affinity: 'Fuego',
      ability: 'Hace 7 de daño al enemigo.',
      imageUrl: '$_storageBase/fuego_infernal.jpg',
    ),
    const CardModel(
      id: 'catedral_carmesi',
      name: 'Catedral Carmesí',
      energyCost: 2,
      attack: 0,
      health: 0,
      value: 2,
      category: CardCategory.campo,
      type: CardType.special,
      affinity: 'Oscura',
      ability: 'Aumenta en 2 el daño de los ataques y efectos.',
      imageUrl: '$_storageBase/catedral_carmesi.jpg',
    ),
  ];

  static const String logoUrl = '$_storageBase/card_quest_logo.png';

  /// Busca coincidencia por nombre de archivo
  static CardModel? findMatchByFileName(String fileName) {
    final clean = fileName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    for (final template in defaultTemplates) {
      final templateKey = template.id.replaceAll('_', '');
      final nameKey = template.name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

      if (clean.contains(templateKey) || clean.contains(nameKey)) {
        return template;
      }
    }
    return null;
  }
}
