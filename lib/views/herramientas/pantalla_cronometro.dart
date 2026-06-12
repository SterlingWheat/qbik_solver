import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/cronometro_provider.dart';
import '../../widgets/comunes/fondo_decorativo.dart';
import '../../widgets/dialogos/dialogo_disciplina.dart';
import '../../widgets/dialogos/dialogo_guardar_tiempo.dart';

class PantallaCronometro extends ConsumerWidget {
  const PantallaCronometro({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Solo leemos el estado inicial para la configuración visual externa, 
    // la reconstrucción rápida la hará un Consumer más abajo.
    final estadoCronometro = ref.watch(cronometroProvider);
    final notifier = ref.read(cronometroProvider.notifier);
    final esOscuro = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: esOscuro ? Colors.white : Colors.black87),
          onPressed: () => context.pop(), 
        ),
        actions: [
          TextButton.icon(
            onPressed: estadoCronometro.estaCorriendo ? null : () async {
              final nuevaDisciplina = await showDialog<String>(
                context: context,
                builder: (ctx) => const DialogoDisciplina(),
              );
              if (nuevaDisciplina != null) {
                notifier.establecerDisciplina(nuevaDisciplina);
              }
            },
            icon: Icon(Icons.category_rounded, color: Theme.of(context).colorScheme.primary),
            label: Text(estadoCronometro.disciplinaActual, style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: FondoDecorativo(
        child: GestureDetector(
          onTapDown: (_) {
            if (estadoCronometro.estaCorriendo) {
              final ms = notifier.detener();
              _mostrarDialogoGuardar(context, ms, estadoCronometro.disciplinaActual, notifier);
            } else {
              notifier.iniciar();
            }
          },
          behavior: HitTestBehavior.opaque,
          child: SizedBox.expand(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.touch_app_rounded, color: Colors.grey, size: 40),
                const SizedBox(height: 16),
                const Text(
                  "Toca cualquier parte para iniciar / detener",
                  style: TextStyle(color: Colors.grey, fontSize: 16, fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 40),
                
                Consumer(
                  builder: (context, refLoc, child) {
                    final tiempoActual = refLoc.watch(cronometroProvider).tiempoMostrado;
                    final estaCorriendo = refLoc.watch(cronometroProvider).estaCorriendo;
                    
                    return Text(
                      tiempoActual,
                      style: TextStyle(
                        fontSize: 80,
                        fontWeight: FontWeight.w300,
                        fontFamily: 'monospace',
                        color: estaCorriendo 
                            ? Colors.green.shade400 
                            : (esOscuro ? Colors.white : Colors.black87),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _mostrarDialogoGuardar(BuildContext context, int milisegundos, String disciplina, CronometroNotifier notifier) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => DialogoGuardarTiempo(
        milisegundos: milisegundos,
        disciplina: disciplina,
        alGuardar: () {
          notifier.guardarTiempoEnEstadisticas(milisegundos);
          notifier.descartarTiempo(); 
          context.pop(); 
        },
        alDescartar: () {
          notifier.descartarTiempo();
          context.pop();
        },
      ),
    );
  }
}