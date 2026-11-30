import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Proveedor de estado de conectividad y sincronización de Firestore (Offline First).
/// Monitorea:
/// 1. Conexión a Internet (Online vs Offline).
/// 2. Estado de sincronización de Firestore (si hay escrituras pendientes en caché local: hasPendingWrites).
class ConnectivityProvider with ChangeNotifier {
  bool _isOnline = true;
  bool _hasPendingWrites = false;
  Timer? _timer;

  bool get isOnline => _isOnline;
  bool get isOffline => !_isOnline;
  bool get hasPendingWrites => _hasPendingWrites;

  ConnectivityProvider() {
    _checkConnection();
    // Verifica periódicamente el estado de red de manera no intrusiva
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _checkConnection());

    // Escucha escrituras locales pendientes en Firestore para retroalimentación visual
    _listenFirestoreSyncStatus();
  }

  Future<void> _checkConnection() async {
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 2));
      final online = result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      if (online != _isOnline) {
        _isOnline = online;
        notifyListeners();
        debugPrint(_isOnline ? '🟢 Conexión reestablecida: ONLINE' : '🟠 Sin conexión: MODO OFFLINE FIRST');
      }
    } catch (_) {
      if (_isOnline) {
        _isOnline = false;
        notifyListeners();
        debugPrint('🟠 Sin conexión: MODO OFFLINE FIRST');
      }
    }
  }

  void _listenFirestoreSyncStatus() {
    // Escucha cambios en snapshots de metadatos para saber si hay datos en cola de subida
    FirebaseFirestore.instance
        .collection('scores')
        .snapshots(includeMetadataChanges: true)
        .listen((snapshot) {
      final pending = snapshot.metadata.hasPendingWrites;
      if (pending != _hasPendingWrites) {
        _hasPendingWrites = pending;
        notifyListeners();
      }
    }, onError: (_) {});
  }

  /// Permite alternar manualmente o forzar chequeo
  Future<void> refresh() async {
    await _checkConnection();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
