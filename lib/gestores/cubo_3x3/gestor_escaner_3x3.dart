import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../modelos/estado_cubo_3x3.dart';
import '../../servicios/validadores/validador_3x3.dart';

/// Estado inmutable para la recolección de caras del cubo 3x3
class GestorEscaner3x3State {
  final Map<String, List<Color>> carasEscaneadas;
  final bool estaProcesando;
  final String? errorValidacion;

  GestorEscaner3x3State({
    this.carasEscaneadas = const {},
    this.estaProcesando = false,
    this.errorValidacion,
  });

  GestorEscaner3x3State copyWith({
    Map<String, List<Color>>? carasEscaneadas,
    bool? estaProcesando,
    String? errorValidacion,
    bool clearError = false,
  }) {
    return GestorEscaner3x3State(
      carasEscaneadas: carasEscaneadas ?? this.carasEscaneadas,
      estaProcesando: estaProcesando ?? this.estaProcesando,
      errorValidacion: clearError ? null : (errorValidacion ?? this.errorValidacion),
    );
  }
}

/// Notifier que orquesta la recolección de las 6 caras y genera el estado final validado
class GestorEscaner3x3Notifier extends Notifier<GestorEscaner3x3State> {
  // Las 6 caras requeridas del cubo
  static const List<String> todasLasCaras = ['U', 'R', 'F', 'D', 'L', 'B'];

  @override
  GestorEscaner3x3State build() {
    return GestorEscaner3x3State();
  }

  void guardarCara(String nombreCara, List<Color> colores) {
    if (colores.length != 9) return;
    
    final nuevasCaras = Map<String, List<Color>>.from(state.carasEscaneadas);
    nuevasCaras[nombreCara] = List.from(colores);
    state = state.copyWith(carasEscaneadas: nuevasCaras, clearError: true);
  }

  bool estanTodasLasCarasListas() {
    for (var cara in todasLasCaras) {
      if (!state.carasEscaneadas.containsKey(cara) || state.carasEscaneadas[cara]!.length != 9) {
        return false;
      }
    }
    return true;
  }

  void limpiarEscaneo() {
    state = GestorEscaner3x3State();
  }

  /// Procesa los colores usando el validador estructural de la app para generar el estado matemático
  EstadoCubo3x3? generarEstadoYValidar() {
    if (!estanTodasLasCarasListas()) {
      state = state.copyWith(errorValidacion: "Faltan caras por escanear.");
      return null;
    }

    try {
      state = state.copyWith(estaProcesando: true, clearError: true);

      // El Validador3x3.validarIngresoUI exige explícitamente el siguiente orden en la matriz:
      // index 0: U, index 1: F, index 2: R, index 3: D, index 4: B, index 5: L
      final List<List<Color>> carasUI = [
        state.carasEscaneadas['U']!,
        state.carasEscaneadas['F']!,
        state.carasEscaneadas['R']!,
        state.carasEscaneadas['D']!,
        state.carasEscaneadas['B']!,
        state.carasEscaneadas['L']!,
      ];

      // Se ejecuta el pipeline oficial de validación física y matemática
      final resultadoValidacion = Validador3x3.validarIngresoUI(carasUI);

      if (resultadoValidacion.esValido) {
        state = state.copyWith(estaProcesando: false);
        // Retornamos el EstadoCubo3x3 que el validador ya construyó con éxito en enteros
        return resultadoValidacion.estadoCubo; 
      } else {
        state = state.copyWith(
          estaProcesando: false,
          errorValidacion: resultadoValidacion.mensajeError ?? "Configuración de cubo imposible.",
        );
        return null;
      }
    } catch (e) {
      state = state.copyWith(
        estaProcesando: false,
        errorValidacion: "Error inesperado al procesar el estado del cubo: $e"
      );
      return null;
    }
  }
}

final gestorEscaner3x3Provider = NotifierProvider<GestorEscaner3x3Notifier, GestorEscaner3x3State>(GestorEscaner3x3Notifier.new);