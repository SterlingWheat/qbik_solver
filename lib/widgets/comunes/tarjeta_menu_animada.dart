import 'package:flutter/material.dart';

class TarjetaMenuAnimada extends StatefulWidget {
  final int indice;
  final String titulo;
  final IconData icono;
  final VoidCallback alPresionar;

  const TarjetaMenuAnimada({
    super.key,
    required this.indice,
    required this.titulo,
    required this.icono,
    required this.alPresionar,
  });

  @override
  State<TarjetaMenuAnimada> createState() => _TarjetaMenuAnimadaState();
}

class _TarjetaMenuAnimadaState extends State<TarjetaMenuAnimada> with SingleTickerProviderStateMixin {
  late AnimationController _controladorAnimacion;
  late Animation<double> _animacionEscala;

  @override
  void initState() {
    super.initState();
    _controladorAnimacion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _animacionEscala = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controladorAnimacion, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controladorAnimacion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Detección nativa del modo oscuro sin GetX
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTapDown: (_) => _controladorAnimacion.forward(),
      onTapUp: (_) {
        _controladorAnimacion.reverse();
        widget.alPresionar();
      },
      onTapCancel: () => _controladorAnimacion.reverse(),
      child: ScaleTransition(
        scale: _animacionEscala,
        child: Container(
          decoration: BoxDecoration(
            color: esOscuro ? Colors.white.withOpacity(0.08) : Colors.white.withOpacity(0.7),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: esOscuro ? Colors.white.withOpacity(0.15) : Colors.black.withOpacity(0.05),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: esOscuro ? Colors.black26 : Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  widget.icono,
                  size: 32,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.titulo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: esOscuro ? Colors.white.withOpacity(0.9) : Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}