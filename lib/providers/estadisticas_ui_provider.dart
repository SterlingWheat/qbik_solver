import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifier efímero que recuerda el filtro seleccionado en la pantalla de estadísticas.
class EstadisticasUINotifier extends Notifier<String> {
  @override
  String build() {
    // Por defecto inicia mostrando las métricas del Cubo 3x3
    return "Cubo 3x3";
  }

  /// Cambia el filtro activo y reconstruye automáticamente el gráfico.
  void establecerDisciplina(String nuevaDisciplina) {
    state = nuevaDisciplina;
  }
}

// Declaración en sintaxis Riverpod 3.x
final estadisticasUiProvider = NotifierProvider.autoDispose<EstadisticasUINotifier, String>(EstadisticasUINotifier.new);