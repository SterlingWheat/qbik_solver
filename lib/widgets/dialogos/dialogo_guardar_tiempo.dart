import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../gestores/globales/gestor_configuracion.dart';
import '../../gestores/globales/gestor_estadisticas.dart';

class DialogoGuardarTiempo extends ConsumerWidget {
  final int milisegundos;
  final String disciplina;
  final VoidCallback alGuardar;
  final VoidCallback alDescartar;

  const DialogoGuardarTiempo({
    super.key,
    required this.milisegundos,
    required this.disciplina,
    required this.alGuardar,
    required this.alDescartar,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Reutilizamos el formateador estático del gestor de estadísticas
    final tiempoFormateado = GestorEstadisticas.formatearMilisegundos(milisegundos);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: const Text('¡Tiempo detenido!', textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            disciplina,
            style: TextStyle(
              fontSize: 16,
              color: Theme.of(context).colorScheme.primary, // Color dinámico sin Get.theme
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            tiempoFormateado,
            style: const TextStyle(
              fontSize: 40,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            '¿Deseas guardar este tiempo en estadísticas?',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.spaceEvenly,
      actions: [
        TextButton(
          onPressed: () {
            ref.read(configuracionProvider.notifier).ejecutarVibracion();
            alDescartar(); // Ejecuta la función de descarte proporcionada por la vista
          },
          child: const Text('Descartar', style: TextStyle(color: Colors.redAccent)),
        ),
        FilledButton(
          onPressed: () {
            ref.read(configuracionProvider.notifier).ejecutarVibracion();
            alGuardar(); // Ejecuta la función de guardado proporcionada por la vista
          },
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}