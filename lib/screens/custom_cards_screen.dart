import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:card_quest/models/card_model.dart';
import 'package:card_quest/services/card_service.dart';
import 'package:card_quest/services/card_template_helper.dart';
import 'package:card_quest/services/auto_card_sync_service.dart';
import 'package:card_quest/services/storage_service.dart';
import 'package:card_quest/screens/card_3d_rotation_modal.dart';

/// Pantalla donde las demás cartas cargan sus imágenes locales de assets/Cartas,
/// y se permite única y exclusivamente subir la imagen de la carta 'Rey Espectral' a Supabase Storage.
class CustomCardsScreen extends StatefulWidget {
  const CustomCardsScreen({super.key});

  @override
  State<CustomCardsScreen> createState() => _CustomCardsScreenState();
}

class _CustomCardsScreenState extends State<CustomCardsScreen> {
  final CardService _cardService = CardService();
  final StorageService _storageService = StorageService();

  @override
  void initState() {
    super.initState();
    // Ejecuta sincronización automática leyendo info_cartas.txt y subiendo imágenes nuevas
    AutoCardSyncService().syncAllCards();
  }

  /// Abre el modal exclusivo para subir la imagen del Rey Espectral
  void _openUploadReyEspectralModal(CardModel reyEspectral) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _UploadReyEspectralSheet(
        card: reyEspectral,
        storageService: _storageService,
        onUploaded: (updatedCard) async {
          await _cardService.updateCard(updatedCard);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17),
      appBar: AppBar(
        title: const Text('Cartas de Card Quest', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1E1B2E),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: StreamBuilder<List<CardModel>>(
        stream: _cardService.getCardsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Color(0xFFD210EB)));
          }

          final cards = snapshot.data ?? [];
          if (cards.isEmpty) {
            return Center(
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFD210EB)),
                onPressed: () => AutoCardSyncService().syncAllCards(),
                icon: const Icon(Icons.refresh, color: Colors.white),
                label: const Text('Cargar Cartas', style: TextStyle(color: Colors.white)),
              ),
            );
          }

          final bottomInset = MediaQuery.of(context).padding.bottom;

          return GridView.builder(
            // Incluye padding inferior seguro para evitar que la barra de navegación tape las últimas cartas
            padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + bottomInset),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.60,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
            ),
            itemCount: cards.length,
            itemBuilder: (context, index) {
              final card = cards[index];
              final isRey = card.id == 'rey_espectral' || card.name.toLowerCase().contains('rey espectral');

              return _CardTile(
                card: card,
                isReyEspectral: isRey,
                onTap: () => Card3DRotationModal.show(context, card),
                onUploadPressed: (isRey && (card.imageUrl == null || card.imageUrl!.isEmpty))
                    ? () => _openUploadReyEspectralModal(card)
                    : null,
              );
            },
          );
        },
      ),
    );
  }
}

class _CardTile extends StatelessWidget {
  final CardModel card;
  final bool isReyEspectral;
  final VoidCallback? onUploadPressed;
  final VoidCallback? onTap;

  const _CardTile({
    required this.card,
    required this.isReyEspectral,
    this.onUploadPressed,
    this.onTap,
  });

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
    final img = card.imageUrl;

    // 1. Imagen subida a Supabase Storage (URL pública HTTPS)
    if (img != null && img.startsWith('http')) {
      return Image.network(
        img,
        fit: BoxFit.cover,
        loadingBuilder: (ctx, child, progress) {
          if (progress == null) return child;
          return Container(
            color: const Color(0xFF2A2640),
            child: const Center(
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.amber),
            ),
          );
        },
        errorBuilder: (ctx, err, stack) => _placeholderImage(),
      );
    }

    // 2. Imagen local agregada en assets/Cartas/
    if (img != null && img.startsWith('assets/')) {
      return Image.asset(
        img,
        fit: BoxFit.cover,
        errorBuilder: (ctx, err, stack) => _placeholderImage(),
      );
    }

    // 3. Sin imagen aún (Especialmente Rey Espectral antes de subir)
    return _placeholderImage();
  }

  Widget _placeholderImage() {
    return Container(
      color: const Color(0xFF2A2640),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isReyEspectral ? Icons.cloud_upload : Icons.image,
              size: 36,
              color: isReyEspectral ? Colors.amber : Colors.white24,
            ),
            if (isReyEspectral) ...[
              const SizedBox(height: 4),
              const Text(
                'Subir Ilustración',
                style: TextStyle(color: Colors.amber, fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catColor = _categoryColor(card.category);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B2E),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isReyEspectral ? Colors.amber : catColor.withOpacity(0.5),
            width: isReyEspectral ? 2 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: (isReyEspectral ? Colors.amber : catColor).withOpacity(0.18),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Imagen superior
            Stack(
              children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
                  child: SizedBox(
                    height: 110,
                    width: double.infinity,
                    child: _buildCardImage(),
                  ),
                ),

                // Badge de Costo
                Positioned(
                  top: 6,
                  left: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.amber, width: 1),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.bolt, size: 12, color: Colors.amber),
                        Text(
                          '${card.energyCost}',
                          style: const TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),

                // Botón de Subida solo si la carta aún no tiene imagen asignada
                if (onUploadPressed != null)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: InkWell(
                      onTap: onUploadPressed,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.amber,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 4)],
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.upload, size: 14, color: Colors.black),
                            SizedBox(width: 2),
                            Text(
                              'SUBIR',
                              style: TextStyle(color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),

            // Detalles de la carta
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.name,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 13),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Row(
                      children: [
                        Text(
                          card.category.name.toUpperCase(),
                          style: TextStyle(color: catColor, fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '• ${card.affinity}',
                            style: const TextStyle(color: Colors.white54, fontSize: 10),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        card.ability,
                        style: const TextStyle(color: Colors.white60, fontSize: 10),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const Divider(color: Colors.white12, height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.colorize, size: 12, color: Colors.redAccent),
                            const SizedBox(width: 2),
                            Text('${card.attack}', style: const TextStyle(color: Colors.white, fontSize: 11)),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.favorite, size: 12, color: Colors.greenAccent),
                            const SizedBox(width: 2),
                            Text('${card.health}', style: const TextStyle(color: Colors.white, fontSize: 11)),
                          ],
                        ),
                        Row(
                          children: [
                            const Icon(Icons.flash_on, size: 12, color: Colors.purpleAccent),
                            const SizedBox(width: 2),
                            Text('${card.value}', style: const TextStyle(color: Colors.white, fontSize: 11)),
                          ],
                        ),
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
}

/// Hoja modal que restringe la subida únicamente para la carta del Rey Espectral
class _UploadReyEspectralSheet extends StatefulWidget {
  final CardModel card;
  final StorageService storageService;
  final Future<void> Function(CardModel) onUploaded;

  const _UploadReyEspectralSheet({
    required this.card,
    required this.storageService,
    required this.onUploaded,
  });

  @override
  State<_UploadReyEspectralSheet> createState() => _UploadReyEspectralSheetState();
}

class _UploadReyEspectralSheetState extends State<_UploadReyEspectralSheet> {
  File? _selectedFile;
  String? _selectedFileName;
  bool _isUploading = false;
  String? _errorMessage;

  Future<void> _pickImage() async {
    setState(() => _errorMessage = null);

    final picked = await widget.storageService.pickImage(source: ImageSource.gallery);
    if (picked == null) return;

    final fileName = picked.name;

    setState(() {
      _selectedFile = File(picked.path);
      _selectedFileName = fileName;
    });
  }

  Future<void> _upload() async {
    if (_selectedFile == null) return;
    setState(() => _isUploading = true);

    try {
      // Subir a Supabase Storage en el bucket 'imagenes'
      final downloadUrl = await widget.storageService.uploadCardImage(
        cardId: 'rey_espectral',
        imageFile: _selectedFile!,
      );

      // Asignar los parámetros exactos del txt para el Rey Espectral con la nueva URL
      final updatedRey = widget.card.copyWith(
        imageUrl: downloadUrl,
      );

      await widget.onUploaded(updatedRey);

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('¡Imagen del Rey Espectral subida con éxito a Supabase Storage!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Error al subir imagen: $e');
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.amber.withOpacity(0.2), shape: BoxShape.circle),
                child: const Icon(Icons.cloud_upload, color: Colors.amber),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Subir Rey Espectral',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
                    Text(
                      'Solo esta carta permite subida a Storage',
                      style: TextStyle(fontSize: 12, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Selector de imagen
          GestureDetector(
            onTap: _pickImage,
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                color: const Color(0xFF2A2640),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.amber, width: 1.5),
              ),
              child: _selectedFile != null
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.file(_selectedFile!, fit: BoxFit.cover, width: double.infinity),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.photo_library, size: 45, color: Colors.amber),
                        const SizedBox(height: 8),
                        Text(
                          _selectedFileName ?? 'Toca para seleccionar tu imagen descargada',
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          '(Se asignará exclusivamente a la carta del Rey Espectral)',
                          style: TextStyle(color: Colors.amberAccent, fontSize: 11),
                        ),
                      ],
                    ),
            ),
          ),

          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0x33FF0000),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.redAccent),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
          ],

          const SizedBox(height: 20),

          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.amber,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: (_selectedFile == null || _isUploading) ? null : _upload,
            icon: _isUploading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2),
                  )
                : const Icon(Icons.cloud_upload),
            label: Text(
              _isUploading ? 'Subiendo a Supabase Storage...' : 'Subir a Supabase Storage',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
