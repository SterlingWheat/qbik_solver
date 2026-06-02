import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Gestor de estado para el Escáner Inteligente del Cubo 3x3.
/// Maneja el estado de las 6 caras detectadas por la cámara y su conversión
/// al arreglo plano matemático requerido por el Validador y Solver.
class GestorEscaner3x3 extends GetxController {
  // Almacena las 6 caras del cubo. Cada cara tiene 9 colores (si ya fue escaneada) o null.
  // Índices mapeados directamente para Kociemba: 
  // 0:U (Arriba), 1:R (Derecha), 2:F (Frente), 3:D (Abajo), 4:L (Izquierda), 5:B (Atrás)
  final List<List<Color>?> _caras = List.filled(6, null);

  /// Verifica si una cara específica ya fue capturada por la cámara y la IA
  bool caraEstaEscaneada(int indiceCara) {
    return _caras[indiceCara] != null;
  }

  /// Retorna los 9 colores de una cara específica (o una lista vacía si aún no se escanea)
  List<Color> obtenerColoresCara(int indiceCara) {
    return _caras[indiceCara] ?? [];
  }

  /// Guarda los 9 colores detectados por la cámara en la cara correspondiente
  /// y notifica a la UI para que actualice la miniatura en la cruz 2D.
  void guardarCaraEscaneada(int indiceCara, List<Color> colores) {
    if (colores.length != 9) {
      throw Exception("Error del Escáner: Una cara de 3x3 debe detectar exactamente 9 colores.");
    }
    _caras[indiceCara] = List.from(colores); // Clonamos la lista por seguridad
    update(); // Actualiza la UI de GetX
  }

  /// Verifica si el usuario ya escaneó las 6 caras necesarias para resolver el cubo
  bool estaCompleto() {
    return !_caras.contains(null);
  }

  /// Reinicia todo el escáner borrando las caras guardadas (Botón de refresh en la UI)
  void reiniciarEscaner() {
    for (int i = 0; i < 6; i++) {
      _caras[i] = null;
    }
    update();
  }

  /// Convierte las 6 caras (54 stickers en total) a un solo arreglo plano
  /// en el formato oficial URFDLB que espera tu modelo EstadoCubo3x3 y Kociemba.
  List<Color?> obtenerPegatinasPlanas() {
    List<Color?> pegatinasPlanas = [];
    
    // Iteramos en el orden 0 a 5, que por diseño de nuestra UI coincidirá
    // perfectamente con el orden U, R, F, D, L, B exigido por C++.
    for (int i = 0; i < 6; i++) {
      if (_caras[i] != null) {
        pegatinasPlanas.addAll(_caras[i]!);
      } else {
        // Rellenar con 9 nulls si la cara no está escaneada 
        pegatinasPlanas.addAll(List.filled(9, null));
      }
    }
    
    return pegatinasPlanas;
  }
}