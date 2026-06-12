import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gestores/cubo_3x3/gestor_ingreso_3x3.dart';

class PaletaColores3x3 extends ConsumerWidget {
  const PaletaColores3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(gestorIngreso3x3Provider);
    final notifier = ref.read(gestorIngreso3x3Provider.notifier);

    return Wrap(
      spacing: 16,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: GestorIngreso3x3.coloresOficiales.map((color) {
        final estaSeleccionado = estado.colorSeleccionado == color;
        final cantidadUsada = notifier.obtenerCantidadColor(color);
        final estaAgotado = cantidadUsada >= 9; // Un cubo tradicional solo tiene 9 pegatinas por color

        return GestureDetector(
          onTap: () {
            notifier.seleccionarColor(color);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: estaSeleccionado ? Colors.white : Colors.transparent,
                width: 3,
              ),
              boxShadow: estaSeleccionado
                  ? [
                      BoxShadow(
                        color: color.withOpacity(0.6),
                        blurRadius: 10,
                        spreadRadius: 2,
                      )
                    ]
                  : [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      )
                    ],
            ),
            child: estaAgotado
                ? Icon(
                    Icons.check_rounded, 
                    color: color == Colors.white || color == Colors.yellow 
                        ? Colors.black54 
                        : Colors.white70
                  )
                : null,
          ),
        );
      }).toList(),
    );
  }
}