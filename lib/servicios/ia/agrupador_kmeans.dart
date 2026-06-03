import 'package:flutter/material.dart';
import 'dart:math';

/// Implementación de K-Means Clustering para normalizar colores bajo mala iluminación
class AgrupadorKMeans {
  static const List<Color> _coloresBaseRubik = [
    Colors.white,
    Colors.yellow,
    Colors.red,
    Colors.orange,
    Colors.blue,
    Colors.green,
  ];

  /// Recibe todos los colores crudos detectados y los fuerza a 6 categorías perfectas
  static List<Color> normalizarColores(List<Color> coloresCrudos) {
    if (coloresCrudos.isEmpty) return [];

    // 1. Convertir a HSV (Más resistente a cambios de luz)
    List<HSVColor> hsvCrudos = coloresCrudos
        .map((c) => HSVColor.fromColor(c))
        .toList();

    // 2. Inicializar centroides (K=6)
    List<HSVColor> centroides = _coloresBaseRubik
        .map((c) => HSVColor.fromColor(c))
        .toList();
    List<int> asignaciones = List.filled(hsvCrudos.length, 0);

    // 3. Iterar K-Means (10 iteraciones es suficiente para estabilizar)
    for (int iter = 0; iter < 10; iter++) {
      // Asignar al centroide más cercano (midiendo distancia de Matiz/Hue)
      for (int i = 0; i < hsvCrudos.length; i++) {
        double menorDistancia = double.infinity;
        int mejorCentroide = 0;

        for (int k = 0; k < centroides.length; k++) {
          double dist = _distanciaHSV(hsvCrudos[i], centroides[k]);
          if (dist < menorDistancia) {
            menorDistancia = dist;
            mejorCentroide = k;
          }
        }
        asignaciones[i] = mejorCentroide;
      }
    }

    // 4. Mapear de vuelta a los colores puros definidos
    return asignaciones.map((indice) => _coloresBaseRubik[indice]).toList();
  }

  static double _distanciaHSV(HSVColor a, HSVColor b) {
    // Calculamos la distancia circular del Matiz (Hue)
    double dHue = (a.hue - b.hue).abs();
    dHue = min(dHue, 360 - dHue);
    return dHue; // Ignoramos Value (brillo) para evitar falsos positivos por sombras
  }
}
