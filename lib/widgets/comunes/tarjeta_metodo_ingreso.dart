import 'package:flutter/material.dart';

class TarjetaMetodoIngreso extends StatelessWidget {
  final String titulo;
  final String descripcion;
  final IconData icono;
  final Color colorIcono;
  final VoidCallback alPresionar;

  const TarjetaMetodoIngreso({
    super.key,
    required this.titulo,
    required this.descripcion,
    required this.icono,
    required this.colorIcono,
    required this.alPresionar,
  });

  @override
  Widget build(BuildContext context) {
    // Detección nativa del modo oscuro sin GetX
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: alPresionar,
        borderRadius: BorderRadius.circular(20),
        splashColor: colorIcono.withOpacity(0.2),
        highlightColor: colorIcono.withOpacity(0.1),
        child: Ink(
          decoration: BoxDecoration(
            color: esOscuro ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.02),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: esOscuro ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
              width: 1.5,
            ),
          ),
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorIcono.withOpacity(0.15),
                  shape: BoxShape.circle,
                ),
                child: Icon(icono, size: 36, color: colorIcono),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: esOscuro ? Colors.white : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      descripcion,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        color: esOscuro ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 20,
                color: esOscuro ? Colors.white24 : Colors.black26,
              ),
            ],
          ),
        ),
      ),
    );
  }
}