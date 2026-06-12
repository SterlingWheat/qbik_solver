import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifier simple para recordar qué cara estamos enfocando con la cámara.
/// Reemplaza al StateProvider para evitar problemas de tipos e importaciones.
class CaraActivaScanner2x2 extends Notifier<int> {
  @override
  int build() => 0; // Cara inicial por defecto

  void cambiarCara(int nuevoIndice) {
    state = nuevoIndice;
  }
}

final caraActivaScanner2x2Provider = NotifierProvider<CaraActivaScanner2x2, int>(CaraActivaScanner2x2.new);


/// Gestor de estado inmutable para el Escáner Inteligente del Cubo 2x2.
class GestorEscaner2x2 extends Notifier<List<List<Color>?>> {
  
  @override
  List<List<Color>?> build() {
    return List.filled(6, null); // Estado inicial: 6 caras vacías (null)
  }

  bool caraEstaEscaneada(int indiceCara) {
    return state[indiceCara] != null;
  }

  List<Color> obtenerColoresCara(int indiceCara) {
    return state[indiceCara] ?? [];
  }

  void guardarCaraEscaneada(int indiceCara, List<Color> colores) {
    if (colores.length != 4) {
      throw Exception("Error del Escáner: Una cara de 2x2 debe detectar exactamente 4 colores.");
    }
    
    // Inmutabilidad: Creamos una nueva lista base
    final nuevoEstado = List<List<Color>?>.from(state);
    nuevoEstado[indiceCara] = List.from(colores);
    
    state = nuevoEstado; // Esto dispara la reactividad automáticamente
  }

  bool estaCompleto() {
    return !state.contains(null);
  }

  void reiniciarEscaner() {
    state = List.filled(6, null);
  }

  List<Color?> obtenerPegatinasPlanas() {
    List<Color?> pegatinasPlanas = [];
    
    for (int i = 0; i < 6; i++) {
      if (state[i] != null) {
        pegatinasPlanas.addAll(state[i]!);
      } else {
        pegatinasPlanas.addAll([null, null, null, null]);
      }
    }
    
    return pegatinasPlanas;
  }
}

final gestorEscaner2x2Provider = NotifierProvider.autoDispose<GestorEscaner2x2, List<List<Color>?>>(GestorEscaner2x2.new);