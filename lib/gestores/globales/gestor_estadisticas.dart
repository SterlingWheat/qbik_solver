import 'dart:math';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// Definimos un alias para que el código sea más legible
typedef MapaTiempos = Map<String, List<int>>;

/// Gestor que almacena las estadísticas y tiempos guardados
class GestorEstadisticas extends Notifier<MapaTiempos> {
  
  @override
  MapaTiempos build() {
    // Estado inicial en Riverpod
    return {
      'Cubo 3x3': [],
      'Cubo 2x2': [],
      'Pyraminx': [],
    };
  }

  /// Guarda un nuevo tiempo reconstruyendo el mapa de forma inmutable
  void guardarTiempo(String disciplina, int milisegundos) {
    // 1. Creamos una copia del mapa completo
    final nuevoEstado = Map<String, List<int>>.from(state);
    
    if (!nuevoEstado.containsKey(disciplina)) {
      nuevoEstado[disciplina] = [];
    }
    
    // 2. Creamos una copia de la lista específica de esa disciplina
    final nuevaLista = List<int>.from(nuevoEstado[disciplina]!);
    
    // 3. Modificamos la nueva lista
    nuevaLista.add(milisegundos);
    
    // 4. Asignamos la lista al mapa, y el mapa al estado global
    nuevoEstado[disciplina] = nuevaLista;
    state = nuevoEstado;
  }

  List<int> obtenerTiempos(String disciplina) {
    return state[disciplina] ?? [];
  }

  // === CÁLCULOS DE KPIs ===

  String obtenerUltimoTiempo(String disciplina) {
    final tiempos = obtenerTiempos(disciplina);
    if (tiempos.isEmpty) return "--";
    return formatearMilisegundos(tiempos.last);
  }

  String obtenerMejorTiempo(String disciplina) {
    final tiempos = obtenerTiempos(disciplina);
    if (tiempos.isEmpty) return "--";
    return formatearMilisegundos(tiempos.reduce(min));
  }

  String obtenerPeorTiempo(String disciplina) {
    final tiempos = obtenerTiempos(disciplina);
    if (tiempos.isEmpty) return "--";
    return formatearMilisegundos(tiempos.reduce(max));
  }

  String obtenerMedia(String disciplina) {
    final tiempos = obtenerTiempos(disciplina);
    if (tiempos.isEmpty) return "--";
    final suma = tiempos.reduce((a, b) => a + b);
    final media = suma / tiempos.length;
    return formatearMilisegundos(media.round());
  }

  /// Convierte milisegundos al formato de speedcubing (m:ss.mmm)
  static String formatearMilisegundos(int totalMs) {
    final minutos = (totalMs / 60000).floor();
    final segundos = ((totalMs % 60000) / 1000).floor();
    final ms = totalMs % 1000;

    String formateado = "";
    if (minutos > 0) formateado += "$minutos:";
    formateado += "${minutos > 0 ? segundos.toString().padLeft(2, '0') : segundos}.";
    formateado += ms.toString().padLeft(3, '0');
    return formateado;
  }
}

// Provider global para mantener los tiempos guardados mientras la app siga viva
final estadisticasProvider = NotifierProvider<GestorEstadisticas, MapaTiempos>(GestorEstadisticas.new);