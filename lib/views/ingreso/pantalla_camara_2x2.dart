import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

// SOLUCIÓN DE IMPORTACIONES: 
// Usamos rutas absolutas de paquete (package:) para asegurar 
// que el compilador siempre encuentre los Providers y Notifiers,
// sin importar dónde esté ubicado este archivo de vista.
import 'package:qbik_solver/gestores/cubo_2x2/gestor_escaner_2x2.dart';
import 'package:qbik_solver/providers/camara_2x2_provider.dart';

class PantallaCamara2x2 extends ConsumerWidget {
  const PantallaCamara2x2({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos el estado del provider de la cámara (el que llama a Gemini/YOLO)
    final camaraState = ref.watch(camara2x2Provider);
    final camaraNotifier = ref.read(camara2x2Provider.notifier);
    
    // Recuperamos qué cara seleccionó el usuario
    final indiceCara = ref.watch(caraActivaScanner2x2Provider);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            // 1. ESTADO DE ERROR DE PERMISOS (Evita pantalla de carga infinita)
            if (camaraState.errorPermiso != null)
              Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.no_photography_outlined, color: Colors.white54, size: 72),
                    const SizedBox(height: 16),
                    Text(
                      camaraState.errorPermiso!, 
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: () => openAppSettings(),
                      icon: const Icon(Icons.settings),
                      label: const Text("Abrir Configuración"),
                    ),
                    const SizedBox(height: 12),
                    TextButton(
                      onPressed: () => context.pop(),
                      child: const Text("Volver al Escáner", style: TextStyle(color: Colors.white70)),
                    )
                  ],
                ),
              )
            // 2. Vista de cámara (Solo si no hemos procesado aún una imagen)
            else if (camaraState.camaraInicializada && camaraState.controlador != null && camaraState.coloresDetectados == null)
              SizedBox.expand(child: CameraPreview(camaraState.controlador!))
            else if (camaraState.coloresDetectados == null)
              const Center(child: CircularProgressIndicator(color: Colors.greenAccent)),

            // 3. Guía Visual (Solo mientras enfocamos)
            if (camaraState.coloresDetectados == null && camaraState.errorPermiso == null)
              Center(
                child: Container(
                  width: 250, height: 250,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.greenAccent, width: 3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2),
                    itemCount: 4,
                    itemBuilder: (context, index) => Container(
                      decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5), width: 1)),
                    ),
                  ),
                ),
              ),

            // 4. PANTALLA DE REVISIÓN (Aparece cuando la IA devuelve los colores)
            if (camaraState.coloresDetectados != null)
              Container(
                color: Colors.black.withOpacity(0.9),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("Revisa los colores", style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 32),
                      
                      // Cubo detectado interactivo
                      Container(
                        width: 200, height: 200,
                        decoration: BoxDecoration(border: Border.all(color: Colors.black, width: 4), borderRadius: BorderRadius.circular(8)),
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 4, mainAxisSpacing: 4),
                          itemCount: 4,
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => _rotarColorManejoError(index, camaraState.coloresDetectados![index], camaraNotifier),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: camaraState.coloresDetectados![index],
                                  borderRadius: BorderRadius.circular(4)
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text("Toca un color para corregirlo si la IA falló", style: TextStyle(color: Colors.white70, fontSize: 16)),
                      const SizedBox(height: 48),
                      
                      // Botones de acción
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => camaraNotifier.limpiarLectura(),
                            icon: const Icon(Icons.refresh, color: Colors.white),
                            label: const Text("Reintentar", style: TextStyle(color: Colors.white, fontSize: 16)),
                            style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.white), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)),
                          ),
                          const SizedBox(width: 20),
                          FilledButton.icon(
                            onPressed: () async {
                              final coloresFinales = await camaraNotifier.aceptarLectura();
                              if (coloresFinales != null) {
                                ref.read(gestorEscaner2x2Provider.notifier).guardarCaraEscaneada(indiceCara, coloresFinales);
                                if (context.mounted) context.pop();
                              }
                            },
                            icon: const Icon(Icons.check_rounded, size: 24),
                            label: const Text("Aceptar", style: TextStyle(fontSize: 16)),
                            style: FilledButton.styleFrom(backgroundColor: Colors.green, padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ),

            // 5. Botón de captura y UI superior (Oculto durante la revisión o si hay error)
            if (camaraState.coloresDetectados == null && camaraState.errorPermiso == null) ...[
              Positioned(
                top: 16, left: 16,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 32),
                  onPressed: () => context.pop(),
                ),
              ),
              const Positioned(
                top: 24, left: 0, right: 0,
                child: Center(
                  child: Text(
                    'Alinea la cara del cubo',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, shadows: [Shadow(color: Colors.black54, blurRadius: 4)]),
                  ),
                ),
              ),
              Positioned(
                bottom: 40, left: 0, right: 0,
                child: Center(
                  child: camaraState.estaProcesando
                      ? const CircularProgressIndicator(color: Colors.greenAccent)
                      : GestureDetector(
                          onTap: () => camaraNotifier.capturarFoto(),
                          child: Container(
                            width: 76, height: 76,
                            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 4), color: Colors.white.withOpacity(0.2)),
                            child: Center(
                              child: Container(width: 56, height: 56, decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)),
                            ),
                          ),
                        ),
                ),
              ),
            ]
          ],
        ),
      ),
    );
  }

  // Permite al usuario rotar entre los 6 colores oficiales si hay un error de lectura
  void _rotarColorManejoError(int index, Color colorActual, Camara2x2Notifier notifier) {
    final paleta = [Colors.white, Colors.yellow, Colors.red, Colors.orange, Colors.blue, Colors.green];
    int idxActual = paleta.indexOf(colorActual);
    Color colorSiguiente = (idxActual == -1 || idxActual == paleta.length - 1) ? paleta[0] : paleta[idxActual + 1];
    notifier.cambiarColorSticker(index, colorSiguiente);
  }
}