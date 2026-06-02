import 'dart:async';
import 'package:get/get.dart';
import '../../modelos/estado_cubo_3x3.dart';
import '../../gestores/globales/gestor_configuracion.dart';
import '../../gestores/globales/gestor_voz.dart';

/// Controlador de estado para manejar la "Línea de Tiempo" de la resolución del 3x3.
/// Actúa como el motor lógico detrás de los controles de Play/Pause/Avanzar/Retroceder.
class GestorReproduccion3x3 extends GetxController {
  final EstadoCubo3x3 _estadoInicial;
  
  /// La lista de movimientos calculada por el Solver (Ej: ['R', 'U', 'R''])
  final List<String> algoritmoSolucion;
  
  /// Línea de tiempo pre-calculada con el estado exacto (matemático) del cubo en cada paso.
  late final List<EstadoCubo3x3> _historialEstados;

  int _pasoActual = 0;
  bool _estaReproduciendo = false;
  
  // Utilizamos un ID de ciclo para cancelar bucles asíncronos al pausar, 
  // reemplazando el antiguo Timer que no esperaba a la voz.
  int _idReproduccionActual = 0;

  GestorReproduccion3x3({
    required EstadoCubo3x3 estadoInicial,
    required this.algoritmoSolucion,
  }) : _estadoInicial = estadoInicial {
    _precalcularLineaDeTiempo();
  }

  @override
  void onClose() {
    _estaReproduciendo = false;
    _idReproduccionActual++;
    try {
      Get.find<GestorVoz>().detener();
    } catch (e) {
      // Ignorar si el gestor de voz no está instanciado
    }
    super.onClose();
  }

  /// Procesa todo el algoritmo en milisegundos durante la inicialización
  void _precalcularLineaDeTiempo() {
    _historialEstados = [_estadoInicial];
    EstadoCubo3x3 estadoTemporal = _estadoInicial;

    for (String movimiento in algoritmoSolucion) {
      estadoTemporal = estadoTemporal.aplicarMovimiento(movimiento);
      _historialEstados.add(estadoTemporal);
    }
  }

  // --- GETTERS PARA LA UI ---

  EstadoCubo3x3 get estadoActual => _historialEstados[_pasoActual];
  int get pasoActual => _pasoActual;
  int get totalPasos => algoritmoSolucion.length;
  bool get estaReproduciendo => _estaReproduciendo;

  String get movimientoActualStr {
    if (_pasoActual == 0) return "Inicio";
    return algoritmoSolucion[_pasoActual - 1];
  }

  // --- LÓGICA DE NARRACIÓN DE VOZ ---
  
  Future<void> _narrarPasoActual() async {
    try {
      final gestorConfig = Get.find<GestorConfiguracion>();
      if (gestorConfig.narracionVozActiva.value && _pasoActual > 0) {
        // Al usar await aquí, la ejecución se detiene matemáticamente hasta que la voz termine de hablar
        await Get.find<GestorVoz>().narrarMovimiento(movimientoActualStr);
      }
    } catch (e) {
      // Prevenir cuelgues si el gestor de configuración o voz no existen
    }
  }

  // --- CONTROLES DEL REPRODUCTOR ---

  void alternarReproduccion() {
    if (_estaReproduciendo) {
      pausar();
    } else {
      if (_pasoActual >= totalPasos) {
        _pasoActual = 0;
      }
      _reproducir();
    }
  }

  void _reproducir() async {
    _estaReproduciendo = true;
    _idReproduccionActual++;
    final int idCiclo = _idReproduccionActual; 
    update();

    // Narramos el paso en el que estamos antes de empezar a avanzar si reanudamos a la mitad
    if (_pasoActual > 0) {
      await _narrarPasoActual();
    }

    // Bucle asíncrono inteligente
    while (_estaReproduciendo && _pasoActual < totalPasos && _idReproduccionActual == idCiclo) {
      
      // Pequeña pausa natural para que el usuario procese visualmente el movimiento anterior
      await Future.delayed(const Duration(milliseconds: 400));
      if (!_estaReproduciendo || _idReproduccionActual != idCiclo) break;

      _pasoActual++;
      update();

      final bool vozActiva = Get.find<GestorConfiguracion>().narracionVozActiva.value;
      
      if (vozActiva) {
        // El bucle se detiene automáticamente aquí hasta que se termine de dictar el movimiento
        await _narrarPasoActual();
      } else {
        // Reproducción a 1 movimiento por segundo si la voz está apagada
        await Future.delayed(const Duration(milliseconds: 1000));
      }
    }

    // Auto-stop al terminar el algoritmo
    if (_pasoActual >= totalPasos && _idReproduccionActual == idCiclo) {
      pausar();
    }
  }

  void pausar() {
    _estaReproduciendo = false;
    _idReproduccionActual++; // Rompe el bucle while
    try {
      Get.find<GestorVoz>().detener();
    } catch (e) {
      // Ignorar
    }
    update();
  }

  void avanzar() {
    pausar(); 
    if (_pasoActual < totalPasos) {
      _pasoActual++;
      _narrarPasoActual(); 
      update();
    }
  }

  void retroceder() {
    pausar();
    if (_pasoActual > 0) {
      _pasoActual--;
      _narrarPasoActual(); 
      update();
    }
  }

  void saltarA(int paso) {
    pausar();
    if (paso >= 0 && paso <= totalPasos) {
      _pasoActual = paso;
      _narrarPasoActual(); 
      update();
    }
  }
}