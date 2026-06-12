import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// TODO: Dependencias temporales de GetX. Se actualizarán a ref.read() en los pasos 12-17.

import '../gestores/globales/gestor_estadisticas.dart';

/// Clase inmutable que representa el estado visual del cronómetro.
class CronometroState {
  final String tiempoMostrado;
  final bool estaCorriendo;
  final String disciplinaActual;

  CronometroState({
    this.tiempoMostrado = "00.000",
    this.estaCorriendo = false,
    this.disciplinaActual = "Cubo 3x3",
  });

  CronometroState copyWith({
    String? tiempoMostrado,
    bool? estaCorriendo,
    String? disciplinaActual,
  }) {
    return CronometroState(
      tiempoMostrado: tiempoMostrado ?? this.tiempoMostrado,
      estaCorriendo: estaCorriendo ?? this.estaCorriendo,
      disciplinaActual: disciplinaActual ?? this.disciplinaActual,
    );
  }
}

/// Notifier que controla la lógica temporal sin acoplarse a la interfaz gráfica.
class CronometroNotifier extends Notifier<CronometroState> {
  final Stopwatch _stopwatch = Stopwatch();
  Timer? _timerRenderizado;

  @override
  CronometroState build() {
    // Aseguramos que si el usuario sale de la pantalla, el timer se destruya 
    // automáticamente evitando fugas de memoria (memory leaks).
    ref.onDispose(() {
      _timerRenderizado?.cancel();
      _stopwatch.stop();
    });
    
    return CronometroState();
  }

  void establecerDisciplina(String disciplina) {
    state = state.copyWith(disciplinaActual: disciplina);
  }

  void iniciar() {
    _stopwatch.reset();
    _stopwatch.start();
    
    state = state.copyWith(estaCorriendo: true);
    
    // Timer a 60 FPS aprox (cada 16ms) para actualizar la UI suavemente
    _timerRenderizado = Timer.periodic(const Duration(milliseconds: 16), (timer) {
      _actualizarTiempoMostrado();
    });
  }

  /// Detiene el cronómetro y retorna los milisegundos para que la Vista
  /// decida si quiere mostrar un diálogo para guardarlos.
  int detener() {
    _stopwatch.stop();
    _timerRenderizado?.cancel();
    
    _actualizarTiempoMostrado(); 
    state = state.copyWith(estaCorriendo: false);
    
    return _stopwatch.elapsedMilliseconds;
  }

  void descartarTiempo() {
    _stopwatch.reset();
    state = state.copyWith(tiempoMostrado: "00.000");
  }

  void _actualizarTiempoMostrado() {
    final msTotales = _stopwatch.elapsedMilliseconds;
    final minutos = (msTotales / 60000).floor();
    final segundos = ((msTotales % 60000) / 1000).floor();
    final ms = msTotales % 1000;

    String formateado = "";
    if (minutos > 0) {
      formateado += "$minutos:${segundos.toString().padLeft(2, '0')}.";
    } else {
      formateado += "${segundos.toString().padLeft(2, '0')}.";
    }
    formateado += ms.toString().padLeft(3, '0');

    state = state.copyWith(tiempoMostrado: formateado);
  }
  
  /// Puente temporal para guardar en el viejo gestor global.
  void guardarTiempoEnEstadisticas(int milisegundos) {
     // Utilizamos ref.read nativo de Riverpod llamando al Provider de estadísticas
     ref.read(estadisticasProvider.notifier).guardarTiempo(state.disciplinaActual, milisegundos);
  }
}

// Declaración en sintaxis Riverpod 3.x
final cronometroProvider = NotifierProvider.autoDispose<CronometroNotifier, CronometroState>(CronometroNotifier.new);