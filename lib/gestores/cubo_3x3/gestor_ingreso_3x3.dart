import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../modelos/estado_cubo_3x3.dart';

/// Clase de estado inmutable para el ingreso 3x3
class Ingreso3x3State {
  final List<List<Color?>> caras;
  final int caraActual;
  final Color? colorSeleccionado;

  Ingreso3x3State({
    required this.caras,
    this.caraActual = 0,
    this.colorSeleccionado,
  });

  Ingreso3x3State copyWith({
    List<List<Color?>>? caras,
    int? caraActual,
    Color? colorSeleccionado,
  }) {
    return Ingreso3x3State(
      caras: caras ?? this.caras,
      caraActual: caraActual ?? this.caraActual,
      colorSeleccionado: colorSeleccionado ?? this.colorSeleccionado,
    );
  }

  bool get estaCompletamentePintado {
    for (var cara in caras) {
      if (cara.contains(null)) return false;
    }
    return true;
  }
  
  bool get movimientoActualEsHorizontal => caraActual % 2 == 0;
  String get textoDireccionSiguiente => movimientoActualEsHorizontal ? 'Girar a Derecha' : 'Girar Arriba';
  IconData get iconoSiguiente => movimientoActualEsHorizontal ? Icons.arrow_forward_rounded : Icons.arrow_upward_rounded;
  IconData get iconoAnterior => (caraActual - 1) % 2 == 0 ? Icons.arrow_back_rounded : Icons.arrow_downward_rounded;
}

class GestorIngreso3x3 extends Notifier<Ingreso3x3State> {
  static const List<Color> coloresOficiales = [
    Colors.white, Colors.yellow, Colors.red,
    Colors.orange, Colors.green, Colors.blue,
  ];

  final List<String> nombresCaras = [
    'Blanco', 'Verde', 'Rojo', 'Amarillo', 'Azul', 'Naranja'
  ];

  final List<Color> centrosFijos = [
    Colors.white, Colors.green, Colors.red,
    Colors.yellow, Colors.blue, Colors.orange,
  ];

  @override
  Ingreso3x3State build() {
    List<List<Color?>> carasIniciales = List.generate(6, (indexCara) {
      List<Color?> cara = List.filled(9, null);
      cara[4] = centrosFijos[indexCara]; 
      return cara;
    });

    return Ingreso3x3State(caras: carasIniciales);
  }

  String get nombreCaraActual => nombresCaras[state.caraActual];

  void seleccionarColor(Color color) {
    state = state.copyWith(colorSeleccionado: color);
  }

  void pintarPieza(int indicePieza) {
    if (state.colorSeleccionado == null) return;
    if (indicePieza == 4) return; // Regla: Centros fijos
    
    // Clones superficiales necesarios para mantener inmutabilidad
    final nuevasCaras = List<List<Color?>>.from(state.caras);
    final nuevaCara = List<Color?>.from(nuevasCaras[state.caraActual]);

    // Borrador
    if (nuevaCara[indicePieza] == state.colorSeleccionado) {
      nuevaCara[indicePieza] = null;
      nuevasCaras[state.caraActual] = nuevaCara;
      state = state.copyWith(caras: nuevasCaras);
      return;
    }

    if (obtenerCantidadColor(state.colorSeleccionado!) >= 9) return;

    // Asignación de color
    nuevaCara[indicePieza] = state.colorSeleccionado;
    nuevasCaras[state.caraActual] = nuevaCara;
    state = state.copyWith(caras: nuevasCaras);
  }

  int obtenerCantidadColor(Color color) {
    int contador = 0;
    for (var cara in state.caras) {
      for (var pieza in cara) {
        if (pieza == color) contador++;
      }
    }
    return contador;
  }

  void limpiarTodo() {
    final nuevasCaras = List<List<Color?>>.from(state.caras);
    for (int i = 0; i < 6; i++) {
      final nuevaCara = List<Color?>.from(nuevasCaras[i]);
      for (int j = 0; j < 9; j++) {
        if (j != 4) nuevaCara[j] = null;
      }
      nuevasCaras[i] = nuevaCara;
    }
    state = state.copyWith(caras: nuevasCaras);
  }

  void llenarResuelto() {
    final nuevasCaras = List<List<Color?>>.from(state.caras);
    for (int i = 0; i < 6; i++) {
      final nuevaCara = List<Color?>.filled(9, centrosFijos[i]);
      nuevasCaras[i] = nuevaCara;
    }
    state = state.copyWith(caras: nuevasCaras);
  }

  void avanzarCara() {
    if (state.caraActual < 5) {
      state = state.copyWith(caraActual: state.caraActual + 1);
    }
  }

  void retrocederCara() {
    if (state.caraActual > 0) {
      state = state.copyWith(caraActual: state.caraActual - 1);
    }
  }

  EstadoCubo3x3 generarEstadoMatematico() {
    List<int> ordenCaras = [0, 2, 1, 3, 5, 4];

    int colorAInt(Color? c) {
      if (c == Colors.white) return 0;   
      if (c == Colors.red) return 1;     
      if (c == Colors.green) return 2;   
      if (c == Colors.yellow) return 3;  
      if (c == Colors.orange) return 4;  
      if (c == Colors.blue) return 5;    
      return 0; 
    }

    List<int> pegatinas = [];
    for (int i in ordenCaras) {
      for (Color? color in state.caras[i]) {
        pegatinas.add(colorAInt(color));
      }
    }

    return EstadoCubo3x3(pegatinas);
  }
}

final gestorIngreso3x3Provider = NotifierProvider.autoDispose<GestorIngreso3x3, Ingreso3x3State>(GestorIngreso3x3.new);