import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../gestores/cubo_3x3/gestor_reproduccion_3x3.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaSolucionPasos3x3 extends StatefulWidget {
  final GestorReproduccion3x3 reproductor;

  const PantallaSolucionPasos3x3({
    super.key,
    required this.reproductor,
  });

  @override
  State<PantallaSolucionPasos3x3> createState() => _PantallaSolucionPasos3x3State();
}

class _PantallaSolucionPasos3x3State extends State<PantallaSolucionPasos3x3> {
  
  @override
  void dispose() {
    // Liberamos el reproductor al salir para apagar timers y detener la lectura de voz
    widget.reproductor.dispose();
    super.dispose();
  }

  // Traductor de enteros matemáticos (0-5) a colores reales en la UI
  Color _obtenerColor(int valorGema) {
    switch (valorGema) {
      case 0: return Colors.white;
      case 1: return Colors.red;
      case 2: return Colors.green;
      case 3: return Colors.yellow;
      case 4: return Colors.orange;
      case 5: return Colors.blue;
      default: return Colors.grey.shade800;
    }
  }

  @override
  Widget build(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;
    final colorAcento = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Solución 3x3'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
          onPressed: () => context.pop(),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: ListenableBuilder(
            listenable: widget.reproductor,
            builder: (context, child) {
              final pasoActual = widget.reproductor.pasoActual;
              final totalPasos = widget.reproductor.totalPasos;
              final movimiento = widget.reproductor.movimientoActualStr;
              final estaReproduciendo = widget.reproductor.estaReproduciendo;
              
              // Obtenemos la lista plana de 54 enteros del estado actual del cubo
              final pegatinasActuales = widget.reproductor.estadoActual.pegatinas;

              return Column(
                children: [
                  const SizedBox(height: 16),
                  
                  // Indicador de Progreso Flotante
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: colorAcento.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Movimiento $pasoActual de $totalPasos',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: colorAcento,
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 20),

                  // Texto del Movimiento en Letra Gigante
                  Text(
                    pasoActual == 0 ? 'Inicio' : movimiento,
                    style: TextStyle(
                      fontSize: 72,
                      fontWeight: FontWeight.w900,
                      color: colorTexto,
                      letterSpacing: 2,
                    ),
                  ),
                  
                  Text(
                    pasoActual == 0 ? 'Presiona Play para iniciar la guía' : 'Aplica este giro al cubo',
                    style: TextStyle(fontSize: 14, color: colorTexto.withOpacity(0.6)),
                  ),

                  const Spacer(),

                  // Representación interactiva 2D del cubo en su estado actual
                  _construirDesarrolloPlano(pegatinasActuales),

                  const Spacer(),

                  // Panel de Control Remoto Inferior
                  Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                    decoration: BoxDecoration(
                      color: esOscuro ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: esOscuro ? Colors.white24 : Colors.black12,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Retroceder un paso
                        IconButton(
                          iconSize: 36,
                          icon: const Icon(Icons.skip_previous_rounded),
                          color: pasoActual > 0 ? colorTexto : colorTexto.withOpacity(0.2),
                          onPressed: pasoActual > 0 ? widget.reproductor.retroceder : null,
                        ),
                        
                        // Botón de Play / Reproducción Automática
                        GestureDetector(
                          onTap: widget.reproductor.alternarReproduccion,
                          child: Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: colorAcento,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: colorAcento.withOpacity(0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Icon(
                              estaReproduciendo ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 40,
                            ),
                          ),
                        ),
                        
                        // Avanzar un paso
                        IconButton(
                          iconSize: 36,
                          icon: const Icon(Icons.skip_next_rounded),
                          color: pasoActual < totalPasos ? colorTexto : colorTexto.withOpacity(0.2),
                          onPressed: pasoActual < totalPasos ? widget.reproductor.avanzar : null,
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  // --- MODELADO DEL CUBO 3X3 EN DESARROLLO PLANO ---
  
  Widget _construirDesarrolloPlano(List<int> pegatinas) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            _construirCara3x3(0, pegatinas), // U (Arriba)
            const SizedBox(width: 76),
            const SizedBox(width: 76),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _construirCara3x3(4, pegatinas), // L (Izquierda)
            _construirCara3x3(2, pegatinas), // F (Frente)
            _construirCara3x3(1, pegatinas), // R (Derecha)
            _construirCara3x3(5, pegatinas), // B (Atrás)
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            _construirCara3x3(3, pegatinas), // D (Abajo)
            const SizedBox(width: 76),
            const SizedBox(width: 76),
          ],
        ),
      ],
    );
  }

  Widget _construirCara3x3(int indiceCara, List<int> pegatinas) {
    final offset = indiceCara * 9;
    return Container(
      width: 72,
      height: 72,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.black87,
        border: Border.all(color: Colors.black, width: 2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, 
          crossAxisSpacing: 1.5, 
          mainAxisSpacing: 1.5,
        ),
        itemCount: 9,
        itemBuilder: (context, i) {
          final color = _obtenerColor(pegatinas[offset + i]);
          return Container(
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          );
        },
      ),
    );
  }
}