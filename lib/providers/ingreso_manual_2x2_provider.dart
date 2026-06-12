import 'package:flutter_riverpod/flutter_riverpod.dart';

// Ya no importamos GetX. Todo es 100% nativo de Riverpod.
import '../../gestores/cubo_2x2/gestor_ingreso_2x2.dart';
import '../../gestores/cubo_2x2/gestor_reproduccion_2x2.dart';
import '../../servicios/validadores/validador_2x2.dart';
import '../../servicios/solvers/solver_bfs_2x2.dart';

/// Provider que controla únicamente el estado de carga (calculando) de la pantalla 2x2.
class IngresoManual2x2Notifier extends Notifier<bool> {
  
  @override
  bool build() {
    return false; // Inicia en `estaCalculando = false`
  }

  /// Ejecuta la validación y el solver. 
  /// Retorna el Gestor de Reproducción si tiene éxito, o lanza un error si falla.
  Future<GestorReproduccion2x2> ejecutarResolucion() async {
    // ✅ CORRECCIÓN 1: Leemos el estado del ingreso desde Riverpod de forma segura
    final estadoIngreso = ref.read(gestorIngreso2x2Provider);
    
    // Validamos usando la propiedad 'pegatinas' del estado inmutable
    ResultadoValidacion2x2 resultado = Validador2x2.validarArregloPlano(estadoIngreso.pegatinas);
    
    if (!resultado.esValido) {
      throw Exception(resultado.mensajeError ?? "Error de validación");
    }

    final estadoActual = resultado.estadoCubo!;

    // Cortocircuito: Si el cubo ya está resuelto
    if (estadoActual.estaResuelto) {
      throw Exception("✅ El cubo ya está resuelto. ¡No hay nada que calcular!");
    }

    // Activamos el modo de carga
    state = true;

    try {
      // Llamada al Solver asíncrono (BFS)
      List<String> solucion = await SolverBFS2x2.resolver(estadoActual);

      // ✅ CORRECCIÓN 2: Inyectamos 'ref' en el constructor del gestor de reproducción
      return GestorReproduccion2x2(
        ref: ref,
        estadoInicial: estadoActual,
        algoritmoSolucion: solucion,
      );
    } finally {
      // Apagamos el modo de carga
      state = false;
    }
  }
}

// Declaración Riverpod 3.x con autoDispose
final ingresoManual2x2Provider = NotifierProvider.autoDispose<IngresoManual2x2Notifier, bool>(IngresoManual2x2Notifier.new);