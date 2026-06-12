import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class DialogoDisciplina extends StatelessWidget {
  const DialogoDisciplina({super.key});

  @override
  Widget build(BuildContext context) {
    // Detectamos el tema de forma nativa sin GetX
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        'Seleccionar Disciplina',
        textAlign: TextAlign.center,
        style: TextStyle(color: colorTexto, fontWeight: FontWeight.bold),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _construirOpcion(context, 'Cubo 3x3', Icons.grid_on_rounded, esOscuro),
          const SizedBox(height: 8),
          _construirOpcion(context, 'Cubo 2x2', Icons.grid_view_rounded, esOscuro),
          const SizedBox(height: 8),
          _construirOpcion(context, 'Pyraminx', Icons.change_history_rounded, esOscuro),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => context.pop(), // Cancelar cerrando el diálogo sin retornar nada
          child: const Text('Cancelar', style: TextStyle(color: Colors.redAccent)),
        ),
      ],
    );
  }

  Widget _construirOpcion(BuildContext context, String nombre, IconData icono, bool esOscuro) {
    return ListTile(
      leading: Icon(icono, color: Theme.of(context).colorScheme.primary),
      title: Text(
        nombre,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: esOscuro ? Colors.white70 : Colors.black87,
        ),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      tileColor: esOscuro ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.05),
      onTap: () {
        // Retornamos el nombre exacto de la disciplina hacia la pantalla del cronómetro
        context.pop(nombre);
      },
    );
  }
}