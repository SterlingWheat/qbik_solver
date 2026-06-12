import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../gestores/cubo_2x2/gestor_reproduccion_2x2.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaSolucionPasos2x2 extends StatefulWidget {
  final GestorReproduccion2x2 reproductor;

  const PantallaSolucionPasos2x2({
    super.key,
    required this.reproductor,
  });

  @override
  State<PantallaSolucionPasos2x2> createState() => _PantallaSolucionPasos2x2State();
}

class _PantallaSolucionPasos2x2State extends State<PantallaSolucionPasos2x2> {
  
  @override
  void dispose() {
    // Al salir de la pantalla, destruimos el reproductor para detener cualquier
    // reproducción automática o narración de voz pendiente.
    widget.reproductor.dispose();
    super.dispose();
  }

  // Traductor de enteros matemáticos a colores visuales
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
        title: const Text('Solución 2x2'),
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
              final pegatinasActuales = widget.reproductor.estadoActual.pegatinas;

              return Column(
                children: [
                  const SizedBox(height: 20),
                  
                  // Indicador de Pasos
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: colorAcento.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      'Paso $pasoActual de $totalPasos',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: colorAcento,
                      ),
                    ),
                  ),
                  
                  const SizedBox(height: 24),

                  // El movimiento a realizar (Letra grande)
                  Text(
                    pasoActual == 0 ? 'Estado Inicial' : movimiento,
                    style: TextStyle(
                      fontSize: 64,
                      fontWeight: FontWeight.w900,
                      color: colorTexto,
                      letterSpacing: 2,
                    ),
                  ),
                  
                  Text(
                    pasoActual == 0 ? 'Presiona Play para comenzar' : 'Gira esta cara',
                    style: TextStyle(fontSize: 16, color: colorTexto.withOpacity(0.6)),
                  ),

                  const Spacer(),

                  // Representación visual del estado del cubo en 2D (Desarrollo plano)
                  _construirDesarrolloPlano(pegatinasActuales),

                  const Spacer(),

                  // Barra de Controles de Reproducción
                  Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                    decoration: BoxDecoration(
                      color: esOscuro ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(32),
                      border: Border.all(
                        color: esOscuro ? Colors.white24 : Colors.black12,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        IconButton(
                          iconSize: 36,
                          icon: const Icon(Icons.skip_previous_rounded),
                          color: pasoActual > 0 ? colorTexto : colorTexto.withOpacity(0.2),
                          onPressed: pasoActual > 0 ? widget.reproductor.retroceder : null,
                        ),
                        
                        // Botón de Play / Pausa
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

  // --- DIBUJO DE LA CRUZ EN TIEMPO REAL ---
  
  Widget _construirDesarrolloPlano(List<int> pegatinas) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 56),
            _construirCara2x2(0, pegatinas), // U (Arriba)
            const SizedBox(width: 56),
            const SizedBox(width: 56),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _construirCara2x2(4, pegatinas), // L (Izquierda)
            _construirCara2x2(2, pegatinas), // F (Frente)
            _construirCara2x2(1, pegatinas), // R (Derecha)
            _construirCara2x2(5, pegatinas), // B (Atrás)
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 56),
            _construirCara2x2(3, pegatinas), // D (Abajo)
            const SizedBox(width: 56),
            const SizedBox(width: 56),
          ],
        ),
      ],
    );
  }

  Widget _construirCara2x2(int indiceCara, List<int> pegatinas) {
    final offset = indiceCara * 4;
    return Container(
      width: 52,
      height: 52,
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.black87,
        border: Border.all(color: Colors.black, width: 2),
        borderRadius: BorderRadius.circular(4),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2, 
          crossAxisSpacing: 2, 
          mainAxisSpacing: 2,
        ),
        itemCount: 4,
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