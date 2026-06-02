import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../modelos/estado_cubo_3x3.dart';

class GestorIngreso3x3 extends GetxController {
  // 6 caras, cada una con 9 piezas (3x3).
  late List<List<Color?>> caras;
  
  int caraActual = 0;
  Color? colorSeleccionado;

  // Paleta de colores base disponibles para pintar
  static const List<Color> coloresOficiales = [
    Colors.white, Colors.yellow, Colors.red,
    Colors.orange, Colors.green, Colors.blue,
  ];

  // Nombres adaptados a tu secuencia para que el minimapa sea muy claro
  final List<String> nombresCaras = [
    'Blanco', 'Verde', 'Rojo', 'Amarillo', 'Azul', 'Naranja'
  ];

  // Centros fijos exactamente en el orden de tu secuencia
  final List<Color> centrosFijos = [
    Colors.white,   // 0: Cara Inicial
    Colors.green,   // 1: Tras girar a la derecha
    Colors.red,     // 2: Tras girar arriba
    Colors.yellow,  // 3: Tras girar a la derecha
    Colors.blue,    // 4: Tras girar arriba
    Colors.orange,  // 5: Tras girar a la derecha
  ];

  GestorIngreso3x3() {
    _inicializarCaras();
  }

  void _inicializarCaras() {
    caras = List.generate(6, (indexCara) {
      List<Color?> cara = List.filled(9, null);
      cara[4] = centrosFijos[indexCara]; // La pieza central es inamovible
      return cara;
    });
  }

  void seleccionarColor(Color color) {
    colorSeleccionado = color;
    update(); // Reemplaza notifyListeners()
  }

  void pintarPieza(int indicePieza) {
    if (colorSeleccionado == null) return;
    
    // Regla de Oro del 3x3: Los centros NO se pueden pintar ni borrar manualmente
    if (indicePieza == 4) return; 

    // Si la pieza ya tiene el color seleccionado, actuamos como borrador
    if (caras[caraActual][indicePieza] == colorSeleccionado) {
      caras[caraActual][indicePieza] = null;
      update(); // Reemplaza notifyListeners()
      return;
    }

    // En un 3x3 el límite máximo es de 9 piezas por color
    if (obtenerCantidadColor(colorSeleccionado!) >= 9) return; 

    caras[caraActual][indicePieza] = colorSeleccionado;
    update(); // Reemplaza notifyListeners()
  }

  int obtenerCantidadColor(Color color) {
    int contador = 0;
    for (var cara in caras) {
      for (var pieza in cara) {
        if (pieza == color) contador++;
      }
    }
    return contador;
  }

  bool get estaCompletamentePintado {
    for (var cara in caras) {
      if (cara.contains(null)) return false;
    }
    return true;
  }

  // --- MÉTODOS AÑADIDOS PARA LA UI ---
  
  /// Borra todas las pegatinas respetando los centros fijos
  void limpiarTodo() {
    for (int i = 0; i < 6; i++) {
      for (int j = 0; j < 9; j++) {
        if (j != 4) caras[i][j] = null;
      }
    }
    update(); // Reemplaza notifyListeners()
  }

  /// Llena el cubo en su estado resuelto (ideal para testing)
  void llenarResuelto() {
    for (int i = 0; i < 6; i++) {
      for (int j = 0; j < 9; j++) {
        caras[i][j] = centrosFijos[i];
      }
    }
    update(); // Reemplaza notifyListeners()
  }

  // --- NAVEGACIÓN Y CONTEXTO VISUAL ---
  
  bool get movimientoActualEsHorizontal => caraActual % 2 == 0; 
  String get nombreCaraActual => nombresCaras[caraActual];
  String get textoDireccionSiguiente => movimientoActualEsHorizontal ? 'Girar a Derecha' : 'Girar Arriba';
  IconData get iconoSiguiente => movimientoActualEsHorizontal ? Icons.arrow_forward_rounded : Icons.arrow_upward_rounded;
  IconData get iconoAnterior => (caraActual - 1) % 2 == 0 ? Icons.arrow_back_rounded : Icons.arrow_downward_rounded;

  void avanzarCara() {
    if (caraActual < 5) {
      caraActual++;
      update(); // Reemplaza notifyListeners()
    }
  }

  void retrocederCara() {
    if (caraActual > 0) {
      caraActual--;
      update(); // Reemplaza notifyListeners()
    }
  }

  EstadoCubo3x3 generarEstadoMatematico() {
    // Tu UI tiene el orden: 0:Blanco, 1:Verde, 2:Rojo, 3:Amarillo, 4:Azul, 5:Naranja
    // El motor EXIGE: U, R, F, D, L, B
    
    // Reordenamos los índices de tus caras para que coincidan con Kociemba
    List<int> ordenCaras = [
      0, // U (Blanco)
      2, // R (Rojo)
      1, // F (Verde)
      3, // D (Amarillo)
      5, // L (Naranja)
      4  // B (Azul)
    ];

    // Convertimos los colores físicos a los enteros que exige EstadoCubo3x3 (0 a 5)
    int colorAInt(Color? c) {
      if (c == Colors.white) return 0;   // U
      if (c == Colors.red) return 1;     // R
      if (c == Colors.green) return 2;   // F
      if (c == Colors.yellow) return 3;  // D
      if (c == Colors.orange) return 4;  // L
      if (c == Colors.blue) return 5;    // B
      return 0; // Fallback de seguridad
    }

    List<int> pegatinas = [];
    for (int i in ordenCaras) {
      for (Color? color in caras[i]) {
        pegatinas.add(colorAInt(color));
      }
    }

    return EstadoCubo3x3(pegatinas);
  }
}