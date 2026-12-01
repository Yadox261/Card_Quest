import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:rive/rive.dart' show RiveAnimation;
import 'package:image_picker/image_picker.dart';
import 'package:card_quest/providers/auth_provider.dart';
import 'package:card_quest/providers/connectivity_provider.dart';
import 'package:card_quest/services/storage_service.dart';
import 'package:card_quest/services/progress_ranking_service.dart';
import 'package:card_quest/models/user_profile_model.dart';
import 'package:card_quest/models/level_config.dart';
import 'package:card_quest/screens/battle_screen.dart';
import 'package:card_quest/screens/custom_cards_screen.dart';
import 'package:card_quest/screens/progress_ranking_screen.dart';
import 'package:card_quest/screens/deck_builder_screen.dart';

/// Pantalla Principal (Hub / Dashboard) inmersiva estilo videojuego RPG.
/// Cuenta con:
/// - Cabecera superior compacta con Perfil, Avatar rápido y Nivel
/// - Showcase animado con el Samurai (Rive)
/// - Tarjetas de acción estilo RPG (Campaña de Batalla, Grimorio de Cartas, Clasificación Global)
/// - Barra de estadísticas en vivo del jugador (Victorias, Puntos Totales, Nivel Desbloqueado)
class HomeScreen extends StatefulWidget {
  final dynamic user;
  const HomeScreen({super.key, required this.user});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final StorageService _storageService = StorageService();
  final ProgressRankingService _progressService = ProgressRankingService();
  bool _isUploadingAvatar = false;

  Future<void> _changeAvatar() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: Color(0xFFD210EB)),
              title: const Text('Elegir de Galería', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.gallery);
                if (picked != null) _uploadNewAvatar(File(picked.path));
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Color(0xFFD210EB)),
              title: const Text('Tomar Foto con Cámara', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.camera);
                if (picked != null) _uploadNewAvatar(File(picked.path));
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Abre un selector modal con los 5 niveles oficiales de campaña.
  /// Permite elegir el nivel desbloqueado contra el cual combatir o rejugar niveles anteriores.
  void _showCampaignLevelSelector({
    required String userId,
    required String displayName,
    required int unlockedLevel,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF161226),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottomInset = MediaQuery.of(ctx).padding.bottom;
        final maxSheetHeight = MediaQuery.of(ctx).size.height * 0.85;
        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxSheetHeight),
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(18, 16, 18, 20 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
              // Indicador superior del modal
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'SELECCIONA NIVEL DE CAMPAÑA',
                style: TextStyle(
                  color: Colors.amber,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Desbloqueado hasta el Nivel $unlockedLevel de ${LevelConfig.officialLevels.length}',
                style: const TextStyle(color: Colors.white54, fontSize: 12),
              ),
              const SizedBox(height: 14),

              // Lista de los 5 niveles oficiales
              ...LevelConfig.officialLevels.map((level) {
                final isUnlocked = level.levelNumber <= unlockedLevel;
                final isCurrentMax = level.levelNumber == unlockedLevel;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: isUnlocked ? const Color(0xFF211A36) : const Color(0xFF130F21),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isCurrentMax
                          ? Colors.amber
                          : (isUnlocked ? const Color(0xFFD210EB).withOpacity(0.5) : Colors.white10),
                      width: isCurrentMax ? 1.5 : 1,
                    ),
                  ),
                  child: ListTile(
                    enabled: isUnlocked,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    leading: CircleAvatar(
                      backgroundColor: isUnlocked
                          ? (isCurrentMax ? Colors.amber : const Color(0xFFD210EB))
                          : Colors.white10,
                      child: Icon(
                        isUnlocked ? Icons.sports_kabaddi : Icons.lock,
                        color: isUnlocked ? (isCurrentMax ? Colors.black : Colors.white) : Colors.white38,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Nivel ${level.levelNumber}: ${level.enemyName}',
                      style: TextStyle(
                        color: isUnlocked ? Colors.white : Colors.white38,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      '❤️ ${level.enemyMaxHealth} HP  •  ⚔️ ${level.enemyDamage} Daño base',
                      style: TextStyle(
                        color: isUnlocked ? Colors.white60 : Colors.white24,
                        fontSize: 11,
                      ),
                    ),
                    trailing: isUnlocked
                        ? Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: isCurrentMax ? Colors.amber : const Color(0xFFD210EB),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isCurrentMax ? 'ACTUAL' : 'JUGAR',
                              style: TextStyle(
                                color: isCurrentMax ? Colors.black : Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          )
                        : const Text(
                            'BLOQUEADO',
                            style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                    onTap: isUnlocked
                        ? () {
                            Navigator.pop(ctx);
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BattleScreen(
                                  userId: userId,
                                  userName: displayName,
                                  levelNumber: level.levelNumber,
                                ),
                              ),
                            );
                          }
                        : null,
                  ),
                );
              }),
            ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _uploadNewAvatar(File file) async {
    setState(() => _isUploadingAvatar = true);
    final authProvider = context.read<AuthProvider>();
    final newUrl = await authProvider.updateProfileImage(file);
    if (mounted) {
      setState(() => _isUploadingAvatar = false);
      if (newUrl != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Avatar de Samurai actualizado!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final currentUser = authProvider.currentUser ?? widget.user;
    final photoUrl = currentUser?.photoURL;
    final displayName = currentUser?.displayName ?? 'Samurai';

    return Scaffold(
      backgroundColor: const Color(0xFF0C0A17),
      body: StreamBuilder<UserProfileModel?>(
        stream: _progressService.streamUserProfile(currentUser.uid),
        builder: (context, snapshot) {
          final profile = snapshot.data;
          final unlockedLevel = profile?.highestUnlockedLevel ?? 1;
          final totalWins = profile?.wins ?? 0;
          final totalScore = profile?.totalScore ?? 0;

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // 1. APP BAR ESTILIZADO CON PERFIL Y NIVEL
              SliverAppBar(
                backgroundColor: const Color(0xFF161226),
                pinned: true,
                expandedHeight: 80,
                leadingWidth: 0,
                leading: const SizedBox.shrink(),
                title: Row(
                  children: [
                    // Avatar con indicador de cambio rápido
                    GestureDetector(
                      onTap: _changeAvatar,
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: const Color(0xFFD210EB),
                            child: CircleAvatar(
                              radius: 20,
                              backgroundColor: const Color(0xFF241D3B),
                              backgroundImage: (photoUrl != null && photoUrl.isNotEmpty)
                                  ? NetworkImage(photoUrl)
                                  : null,
                              child: (photoUrl == null || photoUrl.isEmpty)
                                  ? const Icon(Icons.person, color: Colors.white70, size: 22)
                                  : null,
                            ),
                          ),
                          if (_isUploadingAvatar)
                            const Positioned.fill(
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amber),
                            ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(color: Colors.amber, shape: BoxShape.circle),
                              child: const Icon(Icons.camera_alt, size: 9, color: Colors.black),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),

                    // Nombre y Rango del Samurai
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            displayName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Row(
                            children: [
                              const Icon(Icons.shield, size: 12, color: Colors.amber),
                              const SizedBox(width: 4),
                              Text(
                                'Nivel $unlockedLevel • Samurai',
                                style: const TextStyle(color: Colors.white54, fontSize: 11),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                actions: [
                  // Indicador de Conexión (Online / Offline First)
                  Consumer<ConnectivityProvider>(
                    builder: (context, net, _) {
                      return Tooltip(
                        message: net.isOnline
                            ? (net.hasPendingWrites ? 'Online (Sincronizando...)' : 'Online (Conectado)')
                            : 'Modo Offline First (Sin Internet)',
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: net.isOnline
                                ? (net.hasPendingWrites ? Colors.orange.withOpacity(0.2) : Colors.green.withOpacity(0.2))
                                : Colors.red.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: net.isOnline
                                  ? (net.hasPendingWrites ? Colors.orange : Colors.greenAccent)
                                  : Colors.redAccent,
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                net.isOnline
                                    ? (net.hasPendingWrites ? Icons.sync : Icons.wifi)
                                    : Icons.wifi_off,
                                size: 14,
                                color: net.isOnline
                                    ? (net.hasPendingWrites ? Colors.orange : Colors.greenAccent)
                                    : Colors.redAccent,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                net.isOnline
                                    ? (net.hasPendingWrites ? 'SYNC' : 'ONLINE')
                                    : 'OFFLINE',
                                style: TextStyle(
                                  color: net.isOnline
                                      ? (net.hasPendingWrites ? Colors.orange : Colors.greenAccent)
                                      : Colors.redAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                  IconButton(
                    tooltip: 'Cerrar Sesión',
                    icon: const Icon(Icons.logout, color: Colors.redAccent),
                    onPressed: () => context.read<AuthProvider>().logout(),
                  ),
                ],
              ),

              // 2. HERO BANNER ANIMADO CON RIVE (Samurai Hero)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                  child: Container(
                    height: 190,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      gradient: const LinearGradient(
                        colors: [Color(0xFF26183B), Color(0xFF100C1D)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      border: Border.all(color: const Color(0xFFD210EB).withOpacity(0.4), width: 1.5),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFD210EB).withOpacity(0.18),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Stack(
                      children: [
                        // Personaje Rive a la derecha
                        Positioned(
                          right: -10,
                          top: -10,
                          bottom: -10,
                          width: 180,
                          child: const RiveAnimation.asset(
                            'assets/samurai-hero.riv',
                            fit: BoxFit.contain,
                            stateMachines: ['State Machine 1'],
                          ),
                        ),

                        // Textos descriptivos y llamado a la acción
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.amber.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.amber.withOpacity(0.6)),
                                ),
                                child: const Text(
                                  'TEMPORADA ACTIVA',
                                  style: TextStyle(
                                    color: Colors.amber,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Card Quest',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const SizedBox(
                                width: 180,
                                child: Text(
                                  'Enfrenta enemigos, desbloquea cartas y conquista la arena.',
                                  style: TextStyle(color: Colors.white70, fontSize: 11),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // 3. BARRA DE ESTADÍSTICAS RÁPIDAS DEL JUGADOR
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Row(
                    children: [
                      _buildQuickStat(
                        icon: Icons.emoji_events,
                        color: Colors.amber,
                        label: 'Victorias',
                        value: '$totalWins',
                      ),
                      const SizedBox(width: 10),
                      _buildQuickStat(
                        icon: Icons.military_tech,
                        color: const Color(0xFFD210EB),
                        label: 'Puntaje',
                        value: '$totalScore pts',
                      ),
                      const SizedBox(width: 10),
                      _buildQuickStat(
                        icon: Icons.lock_open,
                        color: Colors.cyanAccent,
                        label: 'Nivel Máx',
                        value: '$unlockedLevel / 5',
                      ),
                    ],
                  ),
                ),
              ),

              // 4. SECCIÓN PRINCIPAL: BOTONES DE MODOS DE JUEGO (ESTILO RPG CARDS)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MODOS DE AVENTURA',
                        style: TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Tarjeta 1: MODO COMBATE CON SELECTOR DE NIVELES (1 a 5)
                      _buildGameModeCard(
                        title: 'Modo Batalla',
                        subtitle: 'Elige tu nivel (1-$unlockedLevel desbloqueado) y entra a la arena',
                        icon: Icons.sports_kabaddi,
                        badgeText: 'CAMPAÑA',
                        gradientColors: [const Color(0xFF6B117A), const Color(0xFFD210EB)],
                        buttonColor: Colors.amber,
                        buttonTextColor: Colors.black,
                        buttonText: 'ELEGIR NIVEL Y COMBATIR',
                        onTap: () => _showCampaignLevelSelector(
                          userId: currentUser.uid,
                          displayName: displayName,
                          unlockedLevel: unlockedLevel,
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Tarjeta 2: CONSTRUCTOR DE MAZO (Editar mi mazo de batalla)
                      _buildGameModeCard(
                        title: 'Editar Mi Mazo',
                        subtitle: 'Elige tus 10 cartas favoritas de la colección para luchar',
                        icon: Icons.view_carousel,
                        badgeText: 'ESTRATEGIA',
                        gradientColors: [const Color(0xFF19382E), const Color(0xFF286B54)],
                        buttonColor: const Color(0xFF00E676),
                        buttonTextColor: Colors.black,
                        buttonText: 'ARMAR MAZO (8 CARTAS)',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => DeckBuilderScreen(userId: currentUser.uid),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),

                      // Tarjeta 3: GRIMORIO DE CARTAS Y CREACIÓN
                      _buildGameModeCard(
                        title: 'Grimorio de Cartas',
                        subtitle: 'Explora tus cartas, súbelas a la nube e inspecciónalas en 3D',
                        icon: Icons.style,
                        badgeText: 'COLECCIÓN',
                        gradientColors: [const Color(0xFF1E2648), const Color(0xFF2C3E75)],
                        buttonColor: const Color(0xFF4A6BFF),
                        buttonTextColor: Colors.white,
                        buttonText: 'VER CARTAS',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CustomCardsScreen(),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 14),

                      // Tarjeta 3: RANKING GLOBAL Y LOGROS
                      _buildGameModeCard(
                        title: 'Salón de la Fama',
                        subtitle: 'Compara tu puntaje con guerreros de todo el mundo',
                        icon: Icons.leaderboard,
                        badgeText: 'CLASIFICACIÓN',
                        gradientColors: [const Color(0xFF332014), const Color(0xFF5E391C)],
                        buttonColor: const Color(0xFFE58B35),
                        buttonTextColor: Colors.white,
                        buttonText: 'VER RANKING',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ProgressRankingScreen(currentUserId: currentUser.uid),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildQuickStat({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF161226),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.3), width: 1),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 18),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    label,
                    style: const TextStyle(color: Colors.white38, fontSize: 10),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameModeCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required String badgeText,
    required List<Color> gradientColors,
    required Color buttonColor,
    required Color buttonTextColor,
    required String buttonText,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            colors: [
              gradientColors[0].withOpacity(0.6),
              const Color(0xFF141124),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(color: gradientColors[1].withOpacity(0.5), width: 1.5),
          boxShadow: [
            BoxShadow(
              color: gradientColors[1].withOpacity(0.12),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: gradientColors[1].withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: gradientColors[1].withOpacity(0.6)),
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: gradientColors[1].withOpacity(0.25),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              badgeText,
                              style: TextStyle(
                                color: gradientColors[1],
                                fontSize: 9,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(color: Colors.white60, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 40,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: buttonColor,
                  foregroundColor: buttonTextColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  elevation: 0,
                ),
                onPressed: onTap,
                child: Text(
                  buttonText,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
