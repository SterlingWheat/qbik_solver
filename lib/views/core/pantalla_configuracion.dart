import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Sustituye a Get
import 'package:go_router/go_router.dart';

import '../../gestores/globales/gestor_configuracion.dart';
import '../../providers/tema_provider.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

// Convertimos a ConsumerWidget para escuchar a Riverpod
class PantallaConfiguracion extends ConsumerWidget {
  const PantallaConfiguracion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos los estados de forma reactiva en vez de usar Obx
    final configState = ref.watch(configuracionProvider);
    final configNotifier = ref.read(configuracionProvider.notifier);
    
    final esOscuro = ref.watch(temaProvider);
    final temaNotifier = ref.read(temaProvider.notifier);
    
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FondoDecorativo(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
                    onPressed: () {
                      configNotifier.ejecutarVibracion();
                      context.pop(); // Reemplaza Get.back()
                    },
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Configuración',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: colorTexto),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(24.0),
                physics: const BouncingScrollPhysics(),
                children: [
                  _construirSeccion(
                    esOscuro: esOscuro,
                    titulo: 'Apariencia',
                    hijos: [
                      ListTile(
                        onTap: () => temaNotifier.alternarTema(),
                        leading: Icon(Icons.dark_mode_rounded, color: Theme.of(context).colorScheme.primary),
                        title: Text('Tema Oscuro', style: TextStyle(color: colorTexto, fontWeight: FontWeight.w500)),
                        subtitle: Text('Reduce la fatiga visual', style: TextStyle(color: colorTexto.withOpacity(0.6))),
                        trailing: Switch(
                          value: esOscuro, // Leído directamente desde Riverpod
                          onChanged: (valor) => temaNotifier.establecerTemaOscuro(valor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  
                  _construirSeccion(
                    esOscuro: esOscuro,
                    titulo: 'Inteligencia Artificial',
                    hijos: [
                      ListTile(
                        onTap: () => configNotifier.establecerUsarGeminiAPI(!configState.usarGeminiAPI),
                        leading: Icon(Icons.cloud_sync_rounded, color: Theme.of(context).colorScheme.primary),
                        title: Text('Escáner en la Nube (Gemini)', style: TextStyle(color: colorTexto, fontWeight: FontWeight.w500)),
                        subtitle: Text('Alta precisión. Requiere conexión a internet. Si se desactiva, usará el modelo rápido local.', style: TextStyle(color: colorTexto.withOpacity(0.6))),
                        trailing: Switch(
                          value: configState.usarGeminiAPI,
                          onChanged: (valor) => configNotifier.establecerUsarGeminiAPI(valor),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  _construirSeccion(
                    esOscuro: esOscuro,
                    titulo: 'Accesibilidad y Sistema',
                    hijos: [
                      ListTile(
                        onTap: () => configNotifier.establecerNarracionVoz(!configState.narracionVozActiva),
                        leading: Icon(Icons.record_voice_over_rounded, color: Theme.of(context).colorScheme.primary),
                        title: Text('Narración de Movimientos', style: TextStyle(color: colorTexto, fontWeight: FontWeight.w500)),
                        subtitle: Text('Lee en voz alta las instrucciones de la solución', style: TextStyle(color: colorTexto.withOpacity(0.6))),
                        trailing: Switch(
                          value: configState.narracionVozActiva,
                          onChanged: (valor) => configNotifier.establecerNarracionVoz(valor),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  _construirSeccion(
                    esOscuro: esOscuro,
                    titulo: 'Retroalimentación Hápica',
                    hijos: [
                      ListTile(
                        onTap: () => configNotifier.establecerVibracionActiva(!configState.vibracionActiva),
                        leading: Icon(Icons.vibration_rounded, color: Theme.of(context).colorScheme.primary),
                        title: Text('Vibración Háptica', style: TextStyle(color: colorTexto, fontWeight: FontWeight.w500)),
                        subtitle: Text('Respuesta física al pulsar botones', style: TextStyle(color: colorTexto.withOpacity(0.6))),
                        trailing: Switch(
                          value: configState.vibracionActiva,
                          onChanged: (valor) => configNotifier.establecerVibracionActiva(valor),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _construirSeccion({required String titulo, required bool esOscuro, required List<Widget> hijos}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8.0, bottom: 8.0),
          child: Text(
            titulo.toUpperCase(),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 1.5,
              color: esOscuro ? Colors.white60 : Colors.black54,
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: esOscuro ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: esOscuro ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.08),
              width: 1,
            ),
          ),
          child: Column(children: hijos),
        ),
      ],
    );
  }
}