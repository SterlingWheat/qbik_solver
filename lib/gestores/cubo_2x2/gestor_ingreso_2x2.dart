import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Clase de estado inmutable
class Ingreso2x2State {
  final List<Color?> pegatinas;
  final Color? colorSeleccionado;

  Ingreso2x2State({
    required this.pegatinas,
    this.colorSeleccionado,
  });

  Ingreso2x2State copyWith({
    List<Color?>? pegatinas,
    Color? colorSeleccionado,
  }) {
    return Ingreso2x2State(
      pegatinas: pegatinas ?? this.pegatinas,
      colorSeleccionado: colorSeleccionado ?? this.colorSeleccionado,
    );
  }
}

/// Gestor de estado para el ingreso manual 2x2.
class GestorIngreso2x2 extends Notifier<Ingreso2x2State> {
  
  @override
  Ingreso2x2State build() {
    return Ingreso2x2State(
      pegatinas: List.filled(24, null),
      colorSeleccionado: null,
    );
  }

  void seleccionarColor(Color color) {
    state = state.copyWith(colorSeleccionado: color);
  }

  void pintarPegatina(int indice) {
    if (state.colorSeleccionado != null) {
      final nuevasPegatinas = List<Color?>.from(state.pegatinas);
      
      // Comportamiento de borrador
      if (nuevasPegatinas[indice] == state.colorSeleccionado) {
        nuevasPegatinas[indice] = null;
        state = state.copyWith(pegatinas: nuevasPegatinas);
        return;
      }

      // Validar límite
      int cantidadActual = nuevasPegatinas.where((c) => c == state.colorSeleccionado).length;
      if (cantidadActual >= 4) return;

      nuevasPegatinas[indice] = state.colorSeleccionado;
      state = state.copyWith(pegatinas: nuevasPegatinas);
    }
  }

  void limpiarTodo() {
    state = state.copyWith(pegatinas: List.filled(24, null));
  }

  void llenarResuelto() {
    final colores = [
      Colors.white, Colors.red, Colors.green,
      Colors.yellow, Colors.orange, Colors.blue
    ];
    final nuevasPegatinas = List<Color?>.filled(24, null);
    
    for (int cara = 0; cara < 6; cara++) {
      for (int i = 0; i < 4; i++) {
        nuevasPegatinas[cara * 4 + i] = colores[cara];
      }
    }
    state = state.copyWith(pegatinas: nuevasPegatinas);
  }

  bool estaCompleto() {
    return !state.pegatinas.contains(null);
  }
}

final gestorIngreso2x2Provider = NotifierProvider.autoDispose<GestorIngreso2x2, Ingreso2x2State>(GestorIngreso2x2.new);