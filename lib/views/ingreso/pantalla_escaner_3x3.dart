import 'dart:math';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../gestores/cubo_3x3/gestor_escaner_3x3.dart';
import '../../gestores/cubo_3x3/gestor_reproduccion_3x3.dart';
import '../../gestores/globales/gestor_configuracion.dart';
import '../../modelos/estado_cubo_3x3.dart';
import '../../servicios/solvers/solver_service.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaEscaner3x3 extends StatelessWidget {
  const PantallaEscaner3x3({super.key});

  @override
  Widget build(BuildContext context) {
    // Instanciamos el gestor de estado para el escáner del 3x3
    final gestor = Get.put(GestorEscaner3x3());
    final calculando = false.obs;

    Future<void> resolverCubo() async {
      try {
        calculando.value = true;
        
        // 1. Convertimos los colores físicos a los enteros (0 a 5) que espera el modelo
        List<int> pegatinasInt = gestor.obtenerPegatinasPlanas().map((c) => _colorAInt(c!)).toList();
        
        // 2. Generamos el estado matemático
        EstadoCubo3x3 estadoLimpio = EstadoCubo3x3(pegatinasInt);
        String cadenaSolver = estadoLimpio.generarCadenaSolver();

        // 3. Llamamos al motor nativo C++
        final resultado = await SolverService.solveCube(cadenaSolver);

        if (!resultado.valid) {
          _mostrarSnack('Error', resultado.error.isNotEmpty ? resultado.error : "Cubo escaneado incorrectamente.", true);
          return;
        }

        if (resultado.solved && resultado.moves.isEmpty) {
          _mostrarSnack('Aviso', 'El cubo ya está resuelto.', false);
          return;
        }

        // 4. Iniciamos la reproducción y navegamos a la solución
        final gestorReproduccion = GestorReproduccion3x3(
          estadoInicial: estadoLimpio,
          algoritmoSolucion: resultado.moves,
        );
        Get.toNamed('/solucion-pasos-3x3', arguments: gestorReproduccion);

      } catch (e) {
        _mostrarSnack('Error', 'Error procesando el cubo: $e', true);
      } finally {
        calculando.value = false;
      }
    }

    final txtColor = Get.isDarkMode ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              // --- HEADER ---
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios_new_rounded, color: txtColor),
                      onPressed: () {
                        Get.find<GestorConfiguracion>().ejecutarVibracion();
                        Get.delete<GestorEscaner3x3>();
                        Get.back();
                      },
                    ),
                    Expanded(
                      child: Text(
                        'Escáner 3×3',
                        style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Get.theme.colorScheme.primary),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: gestor.reiniciarEscaner,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Reiniciar'),
                    ),
                  ],
                ),
              ),

              // --- INSTRUCCIONES ---
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Text(
                  'Toca cada recuadro para abrir la cámara.\nSostén el cubo de frente según te indique la IA.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: txtColor.withOpacity(0.65)),
                ),
              ),

              // --- CRUZ 2D (MINIMAPA) ---
              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, box) {
                    final double cellPorAncho = box.maxWidth / 13.0;
                    final double cellPorAlto = box.maxHeight / 9.6;
                    final double tamanoSticker = min(cellPorAncho, cellPorAlto);

                    return Center(
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: GetBuilder<GestorEscaner3x3>(
                          builder: (ctrl) => _construirCruz(ctrl, tamanoSticker),
                        ),
                      ),
                    );
                  },
                ),
              ),

              // --- BOTÓN RESOLVER ---
              GetBuilder<GestorEscaner3x3>(
                builder: (_) => Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: Obx(() {
                      bool bloqueado = !gestor.estaCompleto() || calculando.value;
                      return FilledButton.icon(
                        onPressed: bloqueado ? null : () {
                          Get.find<GestorConfiguracion>().ejecutarVibracion();
                          resolverCubo();
                        },
                        icon: calculando.value
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              )
                            : const Icon(Icons.auto_awesome),
                        label: Text(
                          calculando.value ? 'PROCESANDO IA...' : 'RESOLVER CUBO',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.2),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green.shade600,
                          disabledBackgroundColor: Colors.grey.shade400,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- WIDGETS PRIVADOS ---

  Widget _construirCruz(GestorEscaner3x3 ctrl, double sizeSticker) {
    final double gapCara = sizeSticker * 0.8;
    final double tamanoCara = (sizeSticker * 3) + (sizeSticker * 0.1 * 2);

    final vacio = SizedBox(width: tamanoCara, height: tamanoCara);
    final rowGap = SizedBox(height: gapCara);
    final colGap = SizedBox(width: gapCara);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Fila 1: U (Arriba) -> Índice Kociemba 0
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            vacio, colGap, _construirCaraClick(ctrl, 0, 'U\nArriba', sizeSticker, tamanoCara), colGap, vacio, colGap, vacio
          ],
        ),
        rowGap,
        // Fila 2: L (4), F (2), R (1), B (5)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _construirCaraClick(ctrl, 4, 'L\nIzquierda', sizeSticker, tamanoCara), colGap,
            _construirCaraClick(ctrl, 2, 'F\nFrente', sizeSticker, tamanoCara), colGap,
            _construirCaraClick(ctrl, 1, 'R\nDerecha', sizeSticker, tamanoCara), colGap,
            _construirCaraClick(ctrl, 5, 'B\nAtrás', sizeSticker, tamanoCara),
          ],
        ),
        rowGap,
        // Fila 3: D (Abajo) -> Índice Kociemba 3
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            vacio, colGap, _construirCaraClick(ctrl, 3, 'D\nAbajo', sizeSticker, tamanoCara), colGap, vacio, colGap, vacio
          ],
        ),
      ],
    );
  }

  Widget _construirCaraClick(GestorEscaner3x3 ctrl, int indiceCara, String titulo, double sizeSticker, double tamanoCara) {
    bool estaEscaneada = ctrl.caraEstaEscaneada(indiceCara);
    List<Color> colores = ctrl.obtenerColoresCara(indiceCara);
    final gap = sizeSticker * 0.1;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(titulo, textAlign: TextAlign.center, style: TextStyle(fontSize: sizeSticker * 0.5, fontWeight: FontWeight.bold, color: Colors.grey.shade600)),
        SizedBox(height: gap * 3),
        GestureDetector(
          // 🔥 CORRECCIÓN: Hacemos la función asíncrona para esperar la respuesta de la cámara 🔥
          onTap: () async {
            Get.find<GestorConfiguracion>().ejecutarVibracion();
            
            // Navegamos a la cámara y nos quedamos esperando el resultado (los 9 colores)
            final resultado = await Get.toNamed('/camara-3x3', arguments: {
              'indiceCara': indiceCara,
              'nombreCara': titulo.replaceAll('\n', ' ')
            });

            // Si el usuario aceptó la foto y la cámara devolvió los colores, los guardamos.
            // Esto actualizará automáticamente el ícono por la cuadrícula y verificará el botón Resolver.
            if (resultado != null && resultado is List<Color>) {
              ctrl.guardarCaraEscaneada(indiceCara, resultado);
            }
          },
          child: Container(
            width: tamanoCara,
            height: tamanoCara,
            decoration: BoxDecoration(
              color: estaEscaneada ? Colors.black87 : Get.theme.cardColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: estaEscaneada ? Colors.transparent : Colors.blue.withOpacity(0.5), width: 2),
            ),
            child: estaEscaneada
                ? GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.all(gap),
                    itemCount: 9,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: gap,
                      mainAxisSpacing: gap,
                    ),
                    itemBuilder: (_, i) => Container(
                      decoration: BoxDecoration(
                        color: colores[i],
                        borderRadius: BorderRadius.circular(sizeSticker * 0.2),
                      ),
                    ),
                  )
                : Icon(Icons.camera_alt_rounded, color: Colors.blue.withOpacity(0.7), size: tamanoCara * 0.4),
          ),
        ),
      ],
    );
  }

  int _colorAInt(Color c) {
    if (c == Colors.white) return 0;
    if (c == Colors.red) return 1;
    if (c == Colors.green) return 2;
    if (c == Colors.yellow) return 3;
    if (c == Colors.orange) return 4;
    if (c == Colors.blue) return 5;
    return 0; // Fallback
  }

  void _mostrarSnack(String titulo, String msg, bool esError) {
    Get.snackbar(
      titulo,
      msg,
      snackPosition: SnackPosition.BOTTOM,
      backgroundColor: esError ? Colors.red.shade800 : Colors.green.shade700,
      colorText: Colors.white,
      margin: const EdgeInsets.all(16),
    );
  }
}