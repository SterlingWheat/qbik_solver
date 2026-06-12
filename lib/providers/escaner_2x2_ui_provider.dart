import 'package:flutter_riverpod/flutter_riverpod.dart';

// Importamos los gestores de dominio ya migrados a Riverpod
import '../../gestores/cubo_2x2/gestor_escaner_2x2.dart';
import '../../gestores/cubo_2x2/gestor_reproduccion_2x2.dart';
import '../../servicios/validadores/validador_2x2.dart';
import '../../servicios/solvers/solver_bfs_2x2.dart';

/// Provider que controla el estado de carga (calculando) de la pantalla del Escáner 2x2.
class Escaner2x2UINotifier extends Notifier<bool> {
  
  @override
  bool build() {
    return false; // Inicia en `estaCalculando = false`
  }

  /// Ejecuta la validación y el solver a partir de las caras escaneadas.
  /// Retorna el Gestor de Reproducción si tiene éxito, o lanza un error si falla.
  Future<GestorReproduccion2x2> ejecutarResolucion() async {
    // ✅ CORRECCIÓN 1: Leemos el gestor de escáner de forma 100% nativa con Riverpod (Migrado en Paso 18)
    final gestorEscaner = ref.read(gestorEscaner2x2Provider.notifier);
    
    // 1. Validar la integridad del mapeo plano proveniente del escáner
    ResultadoValidacion2x2 resultado = Validador2x2.validarArregloPlano(
      gestorEscaner.obtenerPegatinasPlanas()
    );
    
    if (!resultado.esValido) {
      throw Exception(resultado.mensajeError ?? "Error de lectura. Revisa que todas las caras estén escaneadas correctamente.");
    }

    final estadoActual = resultado.estadoCubo!;

    // 2. Cortocircuito: Si el cubo ya está resuelto
    if (estadoActual.estaResuelto) {
      throw Exception("✅ El cubo ya está resuelto. ¡No hay nada que calcular!");
    }

    // Activamos el modo de carga (deshabilita el botón en la UI)
    state = true;

    try {
      // 3. Llamada al Solver asíncrono (BFS)
      List<String> solucion = await SolverBFS2x2.resolver(estadoActual);

      // ✅ CORRECCIÓN 2: Pasamos la referencia 'ref' requerida por el nuevo constructor del gestor de reproducción (Paso 20)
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

// Desarrollo bajo la sintaxis oficial de Riverpod 3.x con autoDispose
final escaner2x2UiProvider = NotifierProvider.autoDispose<Escaner2x2UINotifier, bool>(Escaner2x2UINotifier.new);