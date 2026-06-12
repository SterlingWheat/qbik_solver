import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../rutas/rutas_app.dart';
import '../../providers/escaner_2x2_ui_provider.dart';
import '../../gestores/cubo_2x2/gestor_escaner_2x2.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaEscaner2x2 extends ConsumerWidget {
  const PantallaEscaner2x2({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estadoCaras = ref.watch(gestorEscaner2x2Provider);
    final gestorEscaner = ref.read(gestorEscaner2x2Provider.notifier);
    
    final estaCalculando = ref.watch(escaner2x2UiProvider);
    final uiNotifier = ref.read(escaner2x2UiProvider.notifier);
    
    final estaCompleto = gestorEscaner.estaCompleto();

    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Escáner Inteligente 2x2'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded),
            tooltip: 'Reiniciar Escáner',
            onPressed: estaCalculando ? null : () => gestorEscaner.reiniciarEscaner(),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 24),
              Text(
                'Desarrollo Plano',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: colorTexto),
              ),
              const SizedBox(height: 8),
              Text(
                'Toca cualquier cara vacía con el icono de\ncámara para escanearla.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14, color: colorTexto.withOpacity(0.7)),
              ),
              const SizedBox(height: 32),
              
              // Mapa interactivo 2D
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 104),
                              _construirCara(0, estadoCaras[0], ref, context), // U
                              const SizedBox(width: 104),
                              const SizedBox(width: 104),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _construirCara(4, estadoCaras[4], ref, context), // L
                              _construirCara(2, estadoCaras[2], ref, context), // F
                              _construirCara(1, estadoCaras[1], ref, context), // R
                              _construirCara(5, estadoCaras[5], ref, context), // B
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 104),
                              _construirCara(3, estadoCaras[3], ref, context), // D
                              const SizedBox(width: 104),
                              const SizedBox(width: 104),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Botón de Resolver Inferior
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: (estaCalculando || !estaCompleto) ? null : () async {
                      try {
                        final reproductor = await uiNotifier.ejecutarResolucion();
                        if (context.mounted) {
                          context.push(RutasApp.solucionPasos2x2, extra: reproductor);
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(e.toString().replaceAll('Exception: ', '')), backgroundColor: Colors.red.shade800),
                          );
                        }
                      }
                    },
                    icon: estaCalculando 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.memory_rounded),
                    label: Text(estaCalculando ? 'Calculando...' : 'Resolver Cubo', style: const TextStyle(fontSize: 18)),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Widget para dibujar cada cara interactiva
  Widget _construirCara(int indiceCara, List<Color>? colores, WidgetRef ref, BuildContext context) {
    final estaVacia = colores == null;

    return GestureDetector(
      onTap: () {
        // Le decimos al gestor qué cara vamos a escanear y abrimos la cámara
        ref.read(caraActivaScanner2x2Provider.notifier).cambiarCara(indiceCara);
        context.push(RutasApp.camara2x2);
      },
      child: Container(
        width: 100,
        height: 100,
        margin: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: estaVacia ? Colors.blueAccent.withOpacity(0.1) : Colors.black87,
          border: Border.all(
            color: estaVacia ? Colors.blueAccent : Colors.black, 
            width: estaVacia ? 2 : 2.5
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: estaVacia
            ? const Center(
                child: Icon(Icons.camera_alt_rounded, color: Colors.blueAccent, size: 36),
              )
            : GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                padding: EdgeInsets.zero,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, crossAxisSpacing: 3, mainAxisSpacing: 3,
                ),
                itemCount: 4,
                itemBuilder: (context, i) => Container(
                  decoration: BoxDecoration(
                    color: colores[i],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
      ),
    );
  }
}