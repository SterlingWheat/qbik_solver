import 'package:flutter/material.dart';

class LogoAnimado extends StatefulWidget {
  const LogoAnimado({super.key});

  @override
  State<LogoAnimado> createState() => _LogoAnimadoState();
}

class _LogoAnimadoState extends State<LogoAnimado> with SingleTickerProviderStateMixin {
  late AnimationController _controlador;
  late Animation<double> _animacionEscala;
  late Animation<double> _animacionRotacion;

  @override
  void initState() {
    super.initState();
    
    // Configuramos un ciclo infinito de ida y vuelta para dar un efecto de "flotación"
    _controlador = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _animacionEscala = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _controlador, curve: Curves.easeInOut),
    );

    _animacionRotacion = Tween<double>(begin: -0.05, end: 0.05).animate(
      CurvedAnimation(parent: _controlador, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorPrimario = Theme.of(context).colorScheme.primary;

    return AnimatedBuilder(
      animation: _controlador,
      builder: (context, child) {
        return Transform.scale(
          scale: _animacionEscala.value,
          child: Transform.rotate(
            angle: _animacionRotacion.value,
            child: Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: colorPrimario.withOpacity(0.1),
                boxShadow: [
                  BoxShadow(
                    color: colorPrimario.withOpacity(0.2),
                    blurRadius: 24,
                    spreadRadius: 8,
                  ),
                ],
              ),
              child: Icon(
                Icons.view_in_ar_rounded, // Icono representativo del cubo 3D
                size: 80,
                color: colorPrimario,
              ),
            ),
          ),
        );
      },
    );
  }
}