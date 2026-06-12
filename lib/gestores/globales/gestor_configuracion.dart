import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

// Importamos la llave global del router (creada en el archivo 1) para lanzar Snackbars
import '../../providers/router_provider.dart';

/// Clase inmutable que almacena las preferencias del usuario.
/// (Nota: El tema oscuro se maneja ahora desde tema_provider.dart)
class ConfiguracionState {
  final bool vibracionActiva;
  final bool usarGeminiAPI;
  final bool narracionVozActiva;

  ConfiguracionState({
    this.vibracionActiva = true,
    this.usarGeminiAPI = false,
    this.narracionVozActiva = true,
  });

  ConfiguracionState copyWith({
    bool? vibracionActiva,
    bool? usarGeminiAPI,
    bool? narracionVozActiva,
  }) {
    return ConfiguracionState(
      vibracionActiva: vibracionActiva ?? this.vibracionActiva,
      usarGeminiAPI: usarGeminiAPI ?? this.usarGeminiAPI,
      narracionVozActiva: narracionVozActiva ?? this.narracionVozActiva,
    );
  }
}

/// Gestor de configuraciones generales convertido a Notifier.
class GestorConfiguracion extends Notifier<ConfiguracionState> {
  StreamSubscription<List<ConnectivityResult>>? _suscripcionConectividad;

  @override
  ConfiguracionState build() {
    // 1. Iniciar la escucha de red en tiempo real
    _suscripcionConectividad = Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> resultados) {
      if (resultados.contains(ConnectivityResult.none) && state.usarGeminiAPI) {
        state = state.copyWith(usarGeminiAPI: false);
        _mostrarSnackBarNativo(
          'Conexión perdida',
          'El escáner en la nube se ha desactivado automáticamente para usar el modelo local.',
          Colors.orange.shade800,
        );
      }
    });

    // 2. Liberar memoria si el provider se destruye
    ref.onDispose(() {
      _suscripcionConectividad?.cancel();
    });

    // Estado inicial por defecto
    return ConfiguracionState();
  }

  void establecerVibracionActiva(bool valor) {
    state = state.copyWith(vibracionActiva: valor);
    if (state.vibracionActiva) {
      HapticFeedback.vibrate();
    }
  }

  Future<void> establecerUsarGeminiAPI(bool valor) async {
    ejecutarVibracion();

    if (valor == true) {
      final resultados = await Connectivity().checkConnectivity();
      
      if (resultados.contains(ConnectivityResult.none)) {
        _mostrarSnackBarNativo(
          'Sin conexión a Internet',
          'Necesitas internet para habilitar la IA de Gemini. Conéctate a una red e inténtalo de nuevo.',
          Colors.red.shade800,
        );
        return; // Cortocircuito
      }
    }
    
    state = state.copyWith(usarGeminiAPI: valor);
  }

  void ejecutarVibracion() {
    if (state.vibracionActiva) {
      HapticFeedback.vibrate();
    }
  }

  void establecerNarracionVoz(bool valor) {
    state = state.copyWith(narracionVozActiva: valor);
    ejecutarVibracion();
  }

  /// Reemplazo nativo de Get.snackbar utilizando el rootNavigatorKey
  void _mostrarSnackBarNativo(String titulo, String mensaje, Color bgColor) {
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text(mensaje),
            ],
          ),
          backgroundColor: bgColor,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }
}

// Declaración Riverpod 3.x para el gestor de configuración (Global, no autoDispose)
final configuracionProvider = NotifierProvider<GestorConfiguracion, ConfiguracionState>(GestorConfiguracion.new);