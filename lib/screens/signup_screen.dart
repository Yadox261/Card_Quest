import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:card_quest/providers/auth_provider.dart';
import 'package:card_quest/services/storage_service.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _storageService = StorageService();

  File? _avatarFile;
  bool _obscure = true;
  String? _error;

  // ---------- Selector de Avatar (Firebase Storage) ----------
  Future<void> _pickAvatar() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1B2E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.amber),
              title: const Text('Galería', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.gallery);
                if (picked != null) {
                  setState(() => _avatarFile = File(picked.path));
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.amber),
              title: const Text('Cámara', style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.pop(ctx);
                final picked = await _storageService.pickImage(source: ImageSource.camera);
                if (picked != null) {
                  setState(() => _avatarFile = File(picked.path));
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Validaciones (RF-01) ----------
  String? _validateName(String? v) {
    final name = v?.trim() ?? '';
    if (name.length < 3 || name.length > 20) {
      return 'El nombre debe tener entre 3 y 20 caracteres';
    }
    return null;
  }

  String? _validateEmail(String? v) {
    final email = v?.trim() ?? '';
    final re = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
    if (!re.hasMatch(email)) return 'Ingresa un correo electrónico válido';
    return null;
  }

  String? _validatePassword(String? v) {
    final pass = v ?? '';
    if (pass.length < 8) return 'Mínimo 8 caracteres';
    if (!RegExp(r'[a-z]').hasMatch(pass)) return 'Agrega al menos una minúscula';
    if (!RegExp(r'[A-Z]').hasMatch(pass)) return 'Agrega al menos una mayúscula';
    if (!RegExp(r'\d').hasMatch(pass)) return 'Agrega al menos un número';
    if (!RegExp(r'[^A-Za-z0-9]').hasMatch(pass)) return 'Agrega un símbolo especial';
    return null;
  }

  String? _validateConfirm(String? v) {
    if (v != _passCtrl.text) return 'Las contraseñas no coinciden';
    return null;
  }

  // ---------- Registro con AuthProvider ----------
  Future<void> _signUp() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _error = null);

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.register(
      email: _emailCtrl.text.trim(),
      password: _passCtrl.text,
      name: _nameCtrl.text.trim(),
      avatarFile: _avatarFile,
    );

    if (!mounted) return;

    if (success) {
      debugPrint('✅ Registro exitoso vía AuthProvider');
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() => _error = authProvider.errorMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;

    return Scaffold(
      backgroundColor: const Color(0xFF0F0E17),
      appBar: AppBar(
        title: const Text('Crear Cuenta', style: TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF1E1B2E),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Selector visual de Avatar
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: const Color(0xFF2E2A4A),
                      backgroundImage: _avatarFile != null ? FileImage(_avatarFile!) : null,
                      child: _avatarFile == null
                          ? const Icon(Icons.person, size: 55, color: Colors.white54)
                          : null,
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: GestureDetector(
                        onTap: _pickAvatar,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: Colors.amber,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt, color: Colors.black, size: 20),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              const Center(
                child: Text(
                  'Elige tu foto de Samurai (opcional)',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ),
              const SizedBox(height: 20),

              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0x26FF0000),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.redAccent),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],

              // Campo Nombre
              TextFormField(
                controller: _nameCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: _inputDeco('Nombre de Samurai', Icons.person),
                validator: _validateName,
              ),
              const SizedBox(height: 14),

              // Campo Email
              TextFormField(
                controller: _emailCtrl,
                style: const TextStyle(color: Colors.white),
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDeco('Correo Electrónico', Icons.email),
                validator: _validateEmail,
              ),
              const SizedBox(height: 14),

              // Campo Contraseña
              TextFormField(
                controller: _passCtrl,
                style: const TextStyle(color: Colors.white),
                obscureText: _obscure,
                decoration: _inputDeco('Contraseña', Icons.lock).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: Colors.white70),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: _validatePassword,
              ),
              const SizedBox(height: 14),

              // Campo Confirmar Contraseña
              TextFormField(
                controller: _confirmCtrl,
                style: const TextStyle(color: Colors.white),
                obscureText: _obscure,
                decoration: _inputDeco('Confirmar Contraseña', Icons.lock_outline),
                validator: _validateConfirm,
              ),
              const SizedBox(height: 24),

              // Botón de Registro
              MaterialButton(
                height: 50,
                color: const Color(0xFFD210EB),
                disabledColor: const Color(0x66D210EB),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onPressed: isLoading ? null : _signUp,
                child: isLoading
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                      )
                    : const Text(
                        'Registrarse',
                        style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDeco(String hint, IconData icon) {
    return InputDecoration(
      filled: true,
      fillColor: const Color(0xFF1E1B2E),
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.white54),
      prefixIcon: Icon(icon, color: const Color(0xFFD210EB)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFF2E2A44)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD210EB), width: 2),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }
}
