import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gestores/cubo_3x3/gestor_escaner_3x3.dart';

class DespliegueCruz3x3 extends ConsumerWidget {
  const DespliegueCruz3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Escuchamos el nuevo estado y extraemos el mapa de caras
    final estadoEscaner = ref.watch(gestorEscaner3x3Provider);
    final caras = estadoEscaner.carasEscaneadas;
    
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    // 2. Cambiamos 'int indice' por 'String nombreCara'
    Widget construirCara(String nombreCara) {
      final coloresCara = caras[nombreCara];

      // Si la cara no está escaneada o está incompleta
      if (coloresCara == null || coloresCara.length != 9) {
        return Container(
          width: 72,
          height: 72,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: esOscuro ? Colors.grey.shade900 : Colors.grey.shade300,
            border: Border.all(
              color: esOscuro ? Colors.white24 : Colors.black26,
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: Icon(
              Icons.camera_alt_outlined, 
              color: esOscuro ? Colors.white38 : Colors.black38, 
              size: 24,
            ),
          ),
        );
      }

      // Si la cara ya fue escaneada, dibujamos sus 9 pegatinas
      return Container(
        width: 72,
        height: 72,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.black87,
          border: Border.all(color: Colors.black87, width: 2),
          borderRadius: BorderRadius.circular(8),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 2,
              mainAxisSpacing: 2,
            ),
            itemCount: 9,
            itemBuilder: (context, i) {
              return Container(
                decoration: BoxDecoration(
                  color: coloresCara[i],
                  borderRadius: BorderRadius.circular(2),
                ),
              );
            },
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            construirCara('U'), // U (Arriba)
            const SizedBox(width: 76),
            const SizedBox(width: 76),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            construirCara('L'), // L (Izquierda)
            construirCara('F'), // F (Frente)
            construirCara('R'), // R (Derecha)
            construirCara('B'), // B (Atrás)
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 76),
            construirCara('D'), // D (Abajo)
            const SizedBox(width: 76),
            const SizedBox(width: 76),
          ],
        ),
      ],
    );
  }
}