import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gestores/cubo_2x2/gestor_escaner_2x2.dart';

class DespliegueCruz2x2 extends ConsumerWidget {
  const DespliegueCruz2x2({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos el estado inmutable del escáner 2x2
    final caras = ref.watch(gestorEscaner2x2Provider);
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    // Función interna para dibujar cada bloque de 2x2
    Widget construirCara(int indice) {
      final coloresCara = caras[indice];

      // Si la cara aún no ha sido escaneada (null)
      if (coloresCara == null) {
        return Container(
          width: 48,
          height: 48,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: esOscuro ? Colors.grey.shade900 : Colors.grey.shade300,
            border: Border.all(
              color: esOscuro ? Colors.white24 : Colors.black26,
              style: BorderStyle.solid,
            ),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Center(
            child: Icon(
              Icons.camera_alt_outlined, 
              color: esOscuro ? Colors.white38 : Colors.black38, 
              size: 20,
            ),
          ),
        );
      }

      // Si la cara ya fue escaneada, dibujamos sus 4 pegatinas
      return Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: Colors.black87,
          border: Border.all(color: Colors.black87, width: 2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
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

    // Dibujamos el desarrollo plano estándar (Cruz)
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 52), // Espacio vacío
            construirCara(0),          // U (Arriba)
            const SizedBox(width: 52), // Espacio vacío
            const SizedBox(width: 52), // Espacio vacío
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            construirCara(4), // L (Izquierda)
            construirCara(2), // F (Frente)
            construirCara(1), // R (Derecha)
            construirCara(5), // B (Atrás)
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(width: 52), // Espacio vacío
            construirCara(3),          // D (Abajo)
            const SizedBox(width: 52), // Espacio vacío
            const SizedBox(width: 52), // Espacio vacío
          ],
        ),
      ],
    );
  }
}