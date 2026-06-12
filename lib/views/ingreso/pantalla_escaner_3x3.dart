import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../rutas/rutas_app.dart';
import '../../gestores/cubo_3x3/gestor_escaner_3x3.dart';
import '../../gestores/cubo_3x3/gestor_reproduccion_3x3.dart';
import '../../servicios/solvers/solver_service.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

// --- PROVIDER DE UI PARA EL ESCÁNER 3X3 ---
// Maneja el estado de carga (círculo girando) y la llamada al Solver en C++
class Escaner3x3UiNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  Future<GestorReproduccion3x3> ejecutarResolucion() async {
    state = true;
    try {
      final gestor = ref.read(gestorEscaner3x3Provider.notifier);
      
      // Valida físicamente el cubo y lo transforma al modelo matemático
      final estadoValidado = gestor.generarEstadoYValidar();
      
      if (estadoValidado == null) {
        // El error específico ya fue detectado por Validador3x3
        throw Exception(ref.read(gestorEscaner3x3Provider).errorValidacion ?? "Configuración imposible.");
      }

      String cadenaSolver = estadoValidado.generarCadenaSolver();
      final resultado = await SolverService.solveCube(cadenaSolver);

      if (!resultado.valid) {
        throw Exception(resultado.error.isNotEmpty ? resultado.error : "Lectura incorrecta de colores. Revisa las caras.");
      }

      if (resultado.solved && resultado.moves.isEmpty) {
        throw Exception("✅ El cubo ya está resuelto.");
      }

      return GestorReproduccion3x3(
        ref: ref,
        estadoInicial: estadoValidado,
        algoritmoSolucion: resultado.moves,
      );
    } finally {
      state = false;
    }
  }
}

final escaner3x3UiProvider = NotifierProvider.autoDispose<Escaner3x3UiNotifier, bool>(Escaner3x3UiNotifier.new);

// --- VISTA PRINCIPAL DEL ESCÁNER 3X3 ---
class PantallaEscaner3x3 extends ConsumerWidget {
  const PantallaEscaner3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estadoEscaner = ref.watch(gestorEscaner3x3Provider);
    final gestor = ref.read(gestorEscaner3x3Provider.notifier);
    
    final estaCalculando = ref.watch(escaner3x3UiProvider);
    final uiNotifier = ref.read(escaner3x3UiProvider.notifier);

    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    // Escuchar reactivamente los errores de validación arrojados por el modelo
    ref.listen<GestorEscaner3x3State>(
      gestorEscaner3x3Provider,
      (previous, current) {
        if (current.errorValidacion != null && 
            (previous?.errorValidacion != current.errorValidacion)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                current.errorValidacion!,
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              backgroundColor: Colors.red.shade800,
              behavior: SnackBarBehavior.floating,
              margin: const EdgeInsets.all(16),
              duration: const Duration(seconds: 4),
            ),
          );
        }
      },
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Escáner Inteligente 3x3'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded),
            tooltip: 'Reiniciar Escáner',
            onPressed: estaCalculando ? null : () => gestor.limpiarEscaneo(),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              Text(
                'Desarrollo Plano',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: colorTexto),
              ),
              const SizedBox(height: 8),
              Text(
                'Toca cualquier cara vacía con el icono de\ncámara para escanearla.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: colorTexto.withOpacity(0.7)),
              ),
              const SizedBox(height: 32),
              
              // Mapa interactivo 2D construido manualmente (Arquitectura idéntica al 2x2)
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 76),
                              _construirCara('U', estadoEscaner.carasEscaneadas['U'], context, ref),
                              const SizedBox(width: 76),
                              const SizedBox(width: 76),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _construirCara('L', estadoEscaner.carasEscaneadas['L'], context, ref),
                              _construirCara('F', estadoEscaner.carasEscaneadas['F'], context, ref),
                              _construirCara('R', estadoEscaner.carasEscaneadas['R'], context, ref),
                              _construirCara('B', estadoEscaner.carasEscaneadas['B'], context, ref),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 76),
                              _construirCara('D', estadoEscaner.carasEscaneadas['D'], context, ref),
                              const SizedBox(width: 76),
                              const SizedBox(width: 76),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Botón de Resolver Inferior
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: (estaCalculando || !gestor.estanTodasLasCarasListas()) ? null : () async {
                      try {
                        final reproductor = await uiNotifier.ejecutarResolucion();
                        if (context.mounted) {
                          context.push(RutasApp.solucionPasos3x3, extra: reproductor);
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(e.toString().replaceAll('Exception: ', '')),
                              backgroundColor: Colors.red.shade800,
                            ),
                          );
                        }
                      }
                    },
                    icon: estaCalculando 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.memory_rounded),
                    label: Text(estaCalculando ? 'Calculando...' : 'Resolver Cubo', style: const TextStyle(fontSize: 18)),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget para dibujar cada cara interactiva de 3x3 y manejar la navegación a la cámara
  Widget _construirCara(String nombreCara, List<Color>? colores, BuildContext context, WidgetRef ref) {
    final estaVacia = colores == null || colores.length != 9;

    return GestureDetector(
      onTap: () async {
        // Viajamos a la cámara y esperamos los colores de retorno (exactamente como se diseñó el flujo interactivo)
        final coloresCapturados = await context.push<List<Color>>(RutasApp.camara3x3);
        
        // Si el usuario aceptó la lectura en la cámara, inyectamos los colores al gestor
        if (coloresCapturados != null && coloresCapturados.length == 9) {
          ref.read(gestorEscaner3x3Provider.notifier).guardarCara(nombreCara, coloresCapturados);
        }
      },
      child: Container(
        width: 72,
        height: 72,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: estaVacia ? Colors.blueAccent.withOpacity(0.1) : Colors.black87,
          border: Border.all(
            color: estaVacia ? Colors.blueAccent : Colors.black, 
            width: estaVacia ? 2 : 2.5
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: estaVacia
            ? const Center(
                child: Icon(Icons.camera_alt_rounded, color: Colors.blueAccent, size: 28),
              )
            : ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, crossAxisSpacing: 1.5, mainAxisSpacing: 1.5,
                  ),
                  itemCount: 9,
                  itemBuilder: (context, i) => Container(
                    decoration: BoxDecoration(
                      color: colores[i],
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}