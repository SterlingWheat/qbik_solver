import 'package:flutter/material.dart';

class FondoDecorativo extends StatelessWidget {
  final Widget child;
  final bool usarSafeArea;

  const FondoDecorativo({
    super.key,
    required this.child,
    this.usarSafeArea = true,
  });

  @override
  Widget build(BuildContext context) {
    // Detectamos el tema de forma nativa sin GetX
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: esOscuro
              ? [
                  const Color(0xFF0F172A), // Azul noche muy oscuro
                  const Color(0xFF1E293B), // Gris pizarra oscuro
                ]
              : [
                  const Color(0xFFF8FAFC), // Blanco azulado muy claro
                  const Color(0xFFE2E8F0), // Gris pálido
                ],
        ),
      ),
      child: usarSafeArea ? SafeArea(child: child) : child,
    );
  }
}