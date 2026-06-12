import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../modelos/estado_cubo_3x3.dart';
import '../../servicios/solvers/solver_service.dart';
import '../../gestores/cubo_3x3/gestor_reproduccion_3x3.dart';

/// Estado inmutable para el ingreso manual 3x3
class IngresoManual3x3State {
  final List<Color?> pegatinas;
  final Color colorSel;
  final bool calculando;

  IngresoManual3x3State({
    required this.pegatinas,
    required this.colorSel,
    this.calculando = false,
  });

  IngresoManual3x3State copyWith({
    List<Color?>? pegatinas,
    Color? colorSel,
    bool? calculando,
  }) {
    return IngresoManual3x3State(
      pegatinas: pegatinas ?? this.pegatinas,
      colorSel: colorSel ?? this.colorSel,
      calculando: calculando ?? this.calculando,
    );
  }

  bool get completo => pegatinas.every((p) => p != null);
  int cantidad(Color c) => pegatinas.where((p) => p == c).length;
}

/// Notifier que administra los 54 stickers y la conexión con C++
class IngresoManual3x3Notifier extends Notifier<IngresoManual3x3State> {
  static const Map<int, Color> centros = {
    4: Colors.white, 13: Colors.red, 22: Colors.green,
    31: Colors.yellow, 40: Colors.orange, 49: Colors.blue,
  };

  static const List<Color> paleta = [
    Colors.white, Colors.red, Colors.green,
    Colors.yellow, Colors.orange, Colors.blue,
  ];

  @override
  IngresoManual3x3State build() {
    final pegatinasIniciales = List<Color?>.filled(54, null);
    centros.forEach((idx, color) => pegatinasIniciales[idx] = color);
    
    return IngresoManual3x3State(
      pegatinas: pegatinasIniciales,
      colorSel: Colors.white,
    );
  }

  void seleccionarColor(Color color) {
    state = state.copyWith(colorSel: color);
  }

  void pintar(int idx) {
    if (centros.containsKey(idx)) return;
    
    final nuevasPegatinas = List<Color?>.from(state.pegatinas);
    
    if (nuevasPegatinas[idx] == state.colorSel) {
      nuevasPegatinas[idx] = null;
    } else if (state.cantidad(state.colorSel) < 9) {
      nuevasPegatinas[idx] = state.colorSel;
    }
    
    state = state.copyWith(pegatinas: nuevasPegatinas);
  }

  void limpiar() {
    final nuevasPegatinas = List<Color?>.filled(54, null);
    centros.forEach((idx, color) => nuevasPegatinas[idx] = color);
    state = state.copyWith(pegatinas: nuevasPegatinas);
  }

  void llenarResuelto() {
    final nuevasPegatinas = List<Color?>.filled(54, null);
    const colores = [
      Colors.white, Colors.red, Colors.green,
      Colors.yellow, Colors.orange, Colors.blue,
    ];
    for (int cara = 0; cara < 6; cara++) {
      for (int j = 0; j < 9; j++) {
        nuevasPegatinas[cara * 9 + j] = colores[cara];
      }
    }
    state = state.copyWith(pegatinas: nuevasPegatinas);
  }

  Future<GestorReproduccion3x3> resolver() async {
    List<int> p;
    try {
      p = state.pegatinas.map((c) => _colorAInt(c)).toList();
    } catch (e) {
      throw Exception('Faltan colores por pintar o hay colores inválidos.');
    }

    state = state.copyWith(calculando: true);

    try {
      EstadoCubo3x3 estadoLimpio = EstadoCubo3x3(p);
      String cadenaSolver = estadoLimpio.generarCadenaSolver();
      
      final resultado = await SolverService.solveCube(cadenaSolver);

      if (!resultado.valid) {
        throw Exception(resultado.error.isNotEmpty ? resultado.error : "Cubo configurado incorrectamente.");
      }

      if (resultado.solved && resultado.moves.isEmpty) {
        throw Exception("✅ El cubo ya está resuelto.");
      }

      return GestorReproduccion3x3(
        ref: ref,
        estadoInicial: estadoLimpio,
        algoritmoSolucion: resultado.moves,
      );
    } finally {
      state = state.copyWith(calculando: false);
    }
  }

  int _colorAInt(Color? c) {
    if (c == Colors.white)  return 0;
    if (c == Colors.red)    return 1;
    if (c == Colors.green)  return 2;
    if (c == Colors.yellow) return 3;
    if (c == Colors.orange) return 4;
    if (c == Colors.blue)   return 5;
    throw Exception('Color nulo o desconocido');
  }
}

// ¡Esta es la variable que le faltaba a la pantalla!
final ingresoManual3x3Provider = NotifierProvider.autoDispose<IngresoManual3x3Notifier, IngresoManual3x3State>(IngresoManual3x3Notifier.new);