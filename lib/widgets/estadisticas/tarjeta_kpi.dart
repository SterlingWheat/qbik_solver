import 'package:flutter/material.dart';

class TarjetaKPI extends StatelessWidget {
  final String titulo;
  final String valor;
  final IconData icono;
  final Color colorAcento;

  const TarjetaKPI({
    super.key,
    required this.titulo,
    required this.valor,
    required this.icono,
    required this.colorAcento,
  });

  @override
  Widget build(BuildContext context) {
    // Detectamos el tema de forma nativa sin GetX
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      decoration: BoxDecoration(
        color: esOscuro ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.03),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: esOscuro ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
        ),
      ),
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            children: [
              Icon(icono, size: 20, color: colorAcento),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: esOscuro ? Colors.white60 : Colors.black54,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            valor,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
              color: esOscuro ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}