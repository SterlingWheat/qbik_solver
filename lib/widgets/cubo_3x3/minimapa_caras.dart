import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gestores/cubo_3x3/gestor_ingreso_3x3.dart';

class MinimapaCaras extends ConsumerWidget {
  const MinimapaCaras({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(gestorIngreso3x3Provider);

    // Función interna para dibujar cada cuadrito del minimapa
    Widget construirMiniCara(int indiceCara) {
      final cara = estado.caras[indiceCara];
      final estaCompletada = !cara.contains(null);
      final esActual = estado.caraActual == indiceCara;
      
      // El color central identifica la cara (índice 4)
      final colorCentro = cara[4] ?? Colors.grey.shade800;

      return Container(
        width: 26,
        height: 26,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: estaCompletada ? colorCentro : Colors.grey.shade800,
          border: Border.all(
            color: esActual ? Colors.white : Colors.transparent,
            width: esActual ? 2.5 : 0,
          ),
          borderRadius: BorderRadius.circular(4),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 30),
            construirMiniCara(0), // U (Arriba / Blanco)
            const SizedBox(width: 30),
            const SizedBox(width: 30),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            construirMiniCara(4), // L (Izquierda / Azul)
            construirMiniCara(2), // F (Frente / Rojo)
            construirMiniCara(1), // R (Derecha / Verde)
            construirMiniCara(5), // B (Atrás / Naranja)
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 30),
            construirMiniCara(3), // D (Abajo / Amarillo)
            const SizedBox(width: 30),
            const SizedBox(width: 30),
          ],
        ),
      ],
    );
  }
}