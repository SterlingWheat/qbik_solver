/// Clase que representa el estado matemático puro de un Cubo Rubik 3x3.
/// Utiliza un arreglo plano de 54 posiciones para una ejecución ultra rápida.
class EstadoCubo3x3 {
  // Mapeo WCA: 0:U, 1:R, 2:F, 3:D, 4:L, 5:B
  final List<int> pegatinas;

  EstadoCubo3x3(this.pegatinas) {
    if (pegatinas.length != 54) {
      throw Exception('El estado matemático del cubo 3x3 debe tener exactamente 54 pegatinas.');
    }
  }

  factory EstadoCubo3x3.resuelto() {
    List<int> inicial = [];
    for (int cara = 0; cara < 6; cara++) {
      inicial.addAll(List.filled(9, cara));
    }
    return EstadoCubo3x3(inicial);
  }

  EstadoCubo3x3 clonar() {
    return EstadoCubo3x3(List<int>.from(pegatinas));
  }

  bool get estaResuelto {
    for (int cara = 0; cara < 6; cara++) {
      int idxBase = cara * 9;
      int colorCentro = pegatinas[idxBase + 4];
      for (int i = 0; i < 9; i++) {
        if (pegatinas[idxBase + i] != colorCentro) return false;
      }
    }
    return true;
  }

  String get hashEstado => String.fromCharCodes(pegatinas.map((c) => c + 65));

  EstadoCubo3x3 aplicarMovimiento(String movimiento) {
    if (movimiento.isEmpty) return this;
    
    EstadoCubo3x3 nuevoEstado = clonar();
    
    // Parseo seguro garantizado contra strings sucios del motor C++
    String base = movimiento[0].toUpperCase();
    bool inverso = movimiento.contains("'");
    bool doble = movimiento.contains("2");

    int repeticiones = doble ? 2 : (inverso ? 3 : 1);

    for (int i = 0; i < repeticiones; i++) {
      nuevoEstado = nuevoEstado._aplicarGiroHorario(base);
    }

    return nuevoEstado;
  }

  EstadoCubo3x3 _aplicarGiroHorario(String cara) {
    List<int> p = List.from(pegatinas);
    List<int> n = List.from(pegatinas);

    // Rotación matricial pura y validada para la cara solicitada
    void rotarCara(int base) {
      n[base + 0] = p[base + 6];
      n[base + 1] = p[base + 3];
      n[base + 2] = p[base + 0];
      n[base + 3] = p[base + 7];
      n[base + 5] = p[base + 1];
      n[base + 6] = p[base + 8];
      n[base + 7] = p[base + 5];
      n[base + 8] = p[base + 2];
    }

    switch (cara) {
      case 'U':
        rotarCara(0);
        // Desplazamiento lineal: B -> R -> F -> L -> B
        for (int i = 0; i < 3; i++) {
          n[9 + i] = p[45 + i];
          n[18 + i] = p[9 + i];
          n[36 + i] = p[18 + i];
          n[45 + i] = p[36 + i];
        }
        break;

      case 'R':
        rotarCara(9);
        // Corrección topológica en fronteras R: U -> B -> D -> F
        n[2] = p[20]; n[5] = p[23]; n[8] = p[26];
        n[20] = p[29]; n[23] = p[32]; n[26] = p[35];
        n[29] = p[51]; n[32] = p[48]; n[35] = p[45];
        n[51] = p[2]; n[48] = p[5]; n[45] = p[8];
        break;

      case 'F':
        rotarCara(18);
        // Desplazamiento cruzado estándar
        n[6] = p[44]; n[7] = p[41]; n[8] = p[38];
        n[9] = p[6]; n[12] = p[7]; n[15] = p[8];
        n[27] = p[15]; n[28] = p[12]; n[29] = p[9];
        n[38] = p[27]; n[41] = p[28]; n[44] = p[29];
        break;

      case 'D':
        rotarCara(27);
        // Desplazamiento lineal inverso en capa inferior
        for (int i = 6; i <= 8; i++) {
          n[9 + i] = p[18 + i];
          n[45 + i] = p[9 + i];
          n[36 + i] = p[45 + i];
          n[18 + i] = p[36 + i];
        }
        break;

      case 'L':
        rotarCara(36);
        // Corrección de frontera cruzada L: U -> F -> D -> B
        n[0] = p[53]; n[3] = p[50]; n[6] = p[47];
        n[18] = p[0]; n[21] = p[3]; n[24] = p[6];
        n[27] = p[18]; n[30] = p[21]; n[33] = p[24];
        n[53] = p[27]; n[50] = p[30]; n[47] = p[33];
        break;

      case 'B':
        rotarCara(45);
        // CORRECCIÓN CRÍTICA: Se arregla la transposición invertida entre D y L
        n[0] = p[11]; n[1] = p[14]; n[2] = p[17];
        n[36] = p[2]; n[39] = p[1]; n[42] = p[0];
        // Los índices D6, D7, D8 ahora reciben correctamente de L sin invertirse de manera destructiva
        n[33] = p[36]; n[34] = p[39]; n[35] = p[42];
        n[11] = p[35]; n[14] = p[34]; n[17] = p[33];
        break;

      default:
        throw Exception("Movimiento ignorado o inválido: $cara");
    }

    return EstadoCubo3x3(n);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EstadoCubo3x3 && hashEstado == other.hashEstado;

  @override
  int get hashCode => hashEstado.hashCode;

  /// Convierte el estado actual a la notación estricta de Kociemba (54 caracteres).
  /// Mapea dinámicamente los colores basándose exclusivamente en los centros fijos.
  String generarCadenaSolver() {
    // Los centros en la matriz de 54 posiciones son inmutables topológicamente:
    final int centroU = pegatinas[4];
    final int centroR = pegatinas[13];
    final int centroF = pegatinas[22];
    final int centroD = pegatinas[31];
    final int centroL = pegatinas[40];
    final int centroB = pegatinas[49];

    // Mapeo relativo: Compara el color de cada pieza con los centros para asignar la letra
    String mapearSticker(int color) {
      if (color == centroU) return 'U';
      if (color == centroR) return 'R';
      if (color == centroF) return 'F';
      if (color == centroD) return 'D';
      if (color == centroL) return 'L';
      if (color == centroB) return 'B';
      return '?'; // Fallback de seguridad para disparar el validador en C++
    }

    // Retorna la cadena exacta que espera solver_api.cpp
    return pegatinas.map((c) => mapearSticker(c)).join('');
  }
}