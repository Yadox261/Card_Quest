import 'dart:math';
import 'package:flutter/material.dart';
import 'package:card_quest/models/card_model.dart';

/// Modal que hace subir la carta con animación rápida desde abajo,
/// con un sutil giro tridimensional que se asienta y queda fija y nítida
/// en el centro de la pantalla. Permite al usuario tocar e inclinar suavemente si lo desea.
class Card3DRotationModal extends StatefulWidget {
  final CardModel card;

  const Card3DRotationModal({super.key, required this.card});

  static void show(BuildContext context, CardModel card) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Cerrar Carta',
      barrierColor: Colors.black.withOpacity(0.85),
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (ctx, anim1, anim2) => Card3DRotationModal(card: card),
      transitionBuilder: (ctx, anim1, anim2, child) {
        return FadeTransition(opacity: anim1, child: child);
      },
    );
  }

  @override
  State<Card3DRotationModal> createState() => _Card3DRotationModalState();
}

class _Card3DRotationModalState extends State<Card3DRotationModal>
    with SingleTickerProviderStateMixin {
  late AnimationController _entryController;
  late Animation<double> _slideAnimation;
  late Animation<double> _rotationYAnimation;
  late Animation<double> _rotationXAnimation;
  late Animation<double> _scaleAnimation;

  // Interacción táctil suave opcional cuando ya está fija
  double _touchRotationY = 0.0;
  double _touchRotationX = 0.0;

  @override
  void initState() {
    super.initState();

    // Animación de entrada: rápida y fluida (550 ms), se ejecuta 1 sola vez hacia el centro
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    final curve = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutCubic,
    );

    // 1. Desplazamiento desde abajo (ej: +450px) hasta el centro exacto (0.0)
    _slideAnimation = Tween<double>(begin: 450.0, end: 0.0).animate(curve);

    // 2. Rotación 3D que parte inclinada (0.6 rad) y se detiene perfectamente frontal (0.0 rad)
    _rotationYAnimation = Tween<double>(begin: 0.60, end: 0.0).animate(curve);

    // 3. Inclinación X que se estabiliza plana (0.0 rad)
    _rotationXAnimation = Tween<double>(begin: 0.35, end: 0.0).animate(curve);

    // 4. Escala inicial ligeramente menor (0.75 a 1.0)
    _scaleAnimation = Tween<double>(begin: 0.75, end: 1.0).animate(curve);

    // Iniciar animación de subida y asentamiento
    _entryController.forward();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  Color _categoryColor(CardCategory cat) {
    switch (cat) {
      case CardCategory.tropa:
        return Colors.orangeAccent;
      case CardCategory.objeto:
        return Colors.purpleAccent;
      case CardCategory.estructura:
        return Colors.cyanAccent;
      case CardCategory.efecto:
        return Colors.redAccent;
      case CardCategory.campo:
        return Colors.tealAccent;
      case CardCategory.hechizo:
        return Colors.pinkAccent;
    }
  }

  Widget _buildCardImage() {
    final img = widget.card.imageUrl;

    if (img != null && img.startsWith('http')) {
      return Image.network(
        img,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return const Center(child: CircularProgressIndicator(color: Colors.amber));
        },
        errorBuilder: (ctx, err, stack) => _fallbackPlaceholder(),
      );
    }

    if (img != null && img.startsWith('assets/')) {
      return Image.asset(
        img,
        fit: BoxFit.cover,
        errorBuilder: (ctx, err, stack) => _fallbackPlaceholder(),
      );
    }

    return _fallbackPlaceholder();
  }

  Widget _fallbackPlaceholder() {
    return Container(
      color: const Color(0xFF2A2640),
      child: const Center(
        child: Icon(Icons.shield, size: 70, color: Colors.white24),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catColor = _categoryColor(widget.card.category);
    final size = MediaQuery.of(context).size;
    final cardWidth = size.width * 0.80;
    final cardHeight = cardWidth * 1.48;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        alignment: Alignment.center,
        children: [
          // Fondo oscuro; tocarlo cierra la vista
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(color: Colors.transparent),
          ),

          // Carta animada que sube desde abajo y se asienta fija en el centro
          Center(
            child: AnimatedBuilder(
              animation: _entryController,
              builder: (context, child) {
                final translateY = _slideAnimation.value;
                final rotY = _rotationYAnimation.value + _touchRotationY;
                final rotX = _rotationXAnimation.value + _touchRotationX;
                final scale = _scaleAnimation.value;

                final isFront = cos(rotY) >= 0;

                return Transform.translate(
                  offset: Offset(0, translateY),
                  child: Transform.scale(
                    scale: scale,
                    child: GestureDetector(
                      // Permitir al usuario inclinar la carta con el dedo si desea ver reflejos
                      onPanUpdate: (details) {
                        setState(() {
                          _touchRotationY += details.delta.dx * 0.008;
                          _touchRotationX -= details.delta.dy * 0.008;
                          _touchRotationX = _touchRotationX.clamp(-0.3, 0.3);
                        });
                      },
                      onPanEnd: (_) {
                        // Vuelve suavemente a quedar fija de frente
                        setState(() {
                          _touchRotationY = 0.0;
                          _touchRotationX = 0.0;
                        });
                      },
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0016) // Perspectiva 3D
                          ..rotateX(rotX)
                          ..rotateY(rotY),
                        child: isFront
                            ? _buildFrontCard(cardWidth, cardHeight, catColor)
                            : _buildBackCard(cardWidth, cardHeight, catColor),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Botón inferior para cerrar
          Positioned(
            bottom: 30,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1E1B2E),
                side: BorderSide(color: catColor, width: 1.5),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                elevation: 8,
              ),
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, color: Colors.white, size: 20),
              label: const Text('Cerrar', style: TextStyle(color: Colors.white, fontSize: 15)),
            ),
          ),
        ],
      ),
    );
  }

  /// Cara Frontal: Grande, nítida y perfectamente fija en el centro
  Widget _buildFrontCard(double width, double height, Color catColor) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFF141221),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: catColor, width: 3),
        boxShadow: [
          BoxShadow(
            color: catColor.withOpacity(0.45),
            blurRadius: 30,
            spreadRadius: 3,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Cabecera: Nombre y Coste de Energía
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: const Color(0xFF1E1B2E),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.card.name,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bolt, size: 14, color: Colors.black),
                        Text(
                          '${widget.card.energyCost}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Ilustración completa para apreciar todos los detalles
            Expanded(
              flex: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildCardImage(),
                  // Brillo de acabado
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(0.10),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Información de estadísticas y habilidad
            Expanded(
              flex: 4,
              child: Container(
                padding: const EdgeInsets.all(12),
                color: const Color(0xFF1A172B),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: catColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: catColor.withOpacity(0.6)),
                          ),
                          child: Text(
                            widget.card.category.name.toUpperCase(),
                            style: TextStyle(color: catColor, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          'Afinidad: ${widget.card.affinity}',
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                    Text(
                      widget.card.ability,
                      style: const TextStyle(color: Colors.white, fontSize: 13, height: 1.3),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const Divider(color: Colors.white24, height: 1),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _statItem(Icons.colorize, Colors.redAccent, 'ATQ', widget.card.attack),
                        _statItem(Icons.favorite, Colors.greenAccent, 'VIDA', widget.card.health),
                        _statItem(Icons.flash_on, Colors.purpleAccent, 'VALOR', widget.card.value),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Cara Dorsal con el Logo de Card Quest
  Widget _buildBackCard(double width, double height, Color catColor) {
    return Transform(
      alignment: Alignment.center,
      transform: Matrix4.identity()..rotateY(pi),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF141221),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFD210EB), width: 3),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFD210EB).withOpacity(0.45),
              blurRadius: 30,
              spreadRadius: 3,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.center,
                radius: 0.9,
                colors: [Color(0xFF2E1A47), Color(0xFF0F0E17)],
              ),
            ),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: width * 0.55,
                    height: width * 0.55,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: const Color(0xFFD210EB), width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD210EB).withOpacity(0.5),
                          blurRadius: 24,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Image.asset(
                        'assets/card_quest.png',
                        fit: BoxFit.cover,
                        errorBuilder: (ctx, err, stack) => const Icon(
                          Icons.shield,
                          size: 70,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'CARD QUEST',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'SAMURAI BATTLES',
                    style: TextStyle(
                      color: Colors.amber,
                      fontSize: 12,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statItem(IconData icon, Color color, String label, int value) {
    return Row(
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          '$label: $value',
          style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
