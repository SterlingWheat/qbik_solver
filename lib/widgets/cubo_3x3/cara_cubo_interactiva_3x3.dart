import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gestores/cubo_3x3/gestor_ingreso_3x3.dart';

class CaraCuboInteractiva3x3 extends ConsumerWidget {
  const CaraCuboInteractiva3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos el estado inmutable del cubo 3x3
    final estado = ref.watch(gestorIngreso3x3Provider);
    final notifier = ref.read(gestorIngreso3x3Provider.notifier);
    
    // Extraemos las 9 pegatinas de la cara que estamos viendo actualmente
    final pegatinas = estado.caras[estado.caraActual];

    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black87,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.black87, width: 6),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 10,
              offset: const Offset(0, 5),
            )
          ],
        ),
        child: GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 4,
            mainAxisSpacing: 4,
          ),
          itemCount: 9,
          itemBuilder: (context, index) {
            final colorPegatina = pegatinas[index];
            final esCentroFijo = index == 4; // La pieza central (índice 4) no se puede pintar

            return GestureDetector(
              onTap: () {
                if (!esCentroFijo) {
                  notifier.pintarPieza(index);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                decoration: BoxDecoration(
                  color: colorPegatina ?? Colors.grey.shade800,
                  borderRadius: BorderRadius.circular(6),
                  border: esCentroFijo 
                      ? Border.all(color: Colors.white.withOpacity(0.5), width: 2) 
                      : null,
                ),
                child: esCentroFijo 
                    ? const Center(child: Icon(Icons.lock_outline, color: Colors.black54, size: 20))
                    : null,
              ),
            );
          },
        ),
      ),
    );
  }
}