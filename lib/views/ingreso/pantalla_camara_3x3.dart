import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart'; // NUEVO: Para abrir ajustes del SO

import '../../providers/camara_3x3_provider.dart';

/// Pantalla de cámara para el cubo 3x3.
/// Migrada a ConsumerWidget para delegar la gestión del ciclo de vida y estado al camara3x3Provider.
class PantallaCamara3x3 extends ConsumerWidget {
  const PantallaCamara3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos el estado general y leemos el controlador de la cámara
    final camaraState = ref.watch(camara3x3Provider);
    final camaraNotifier = ref.read(camara3x3Provider.notifier);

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
            // 2. Vista de cámara en vivo (Solo visible si no se ha detectado nada aún)
            else if (camaraState.camaraInicializada && camaraState.controlador != null && camaraState.coloresDetectados == null)
              SizedBox.expand(child: CameraPreview(camaraState.controlador!))
            else if (camaraState.coloresDetectados == null)
              const Center(child: CircularProgressIndicator(color: Colors.greenAccent)),

            // 3. Guía Visual (Cuadrícula superpuesta mientras se enfoca)
            if (camaraState.coloresDetectados == null && camaraState.errorPermiso == null)
              Center(
                child: Container(
                  width: 280, height: 280,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.greenAccent, width: 3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3),
                    itemCount: 9,
                    itemBuilder: (context, index) {
                      final esCentro = index == 4;
                      return Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.greenAccent.withOpacity(0.5), width: 1),
                          color: esCentro ? Colors.greenAccent.withOpacity(0.15) : Colors.transparent,
                        ),
                        // El centro tiene un ícono para ayudar a la alineación
                        child: esCentro ? const Icon(Icons.add, color: Colors.greenAccent) : null,
                      );
                    },
                  ),
                ),
              ),

            // 4. PANTALLA DE REVISIÓN (Aparece cuando la IA devuelve los colores)
            if (camaraState.coloresDetectados != null)
              Container(
                color: Colors.black.withOpacity(0.95),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Revisa los colores", 
                        style: TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)
                      ),
                      const SizedBox(height: 32),
                      
                      // Cubo detectado interactivo (Cuadrícula 3x3)
                      Container(
                        width: 240, height: 240,
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.black, width: 4), 
                          borderRadius: BorderRadius.circular(8)
                        ),
                        child: GridView.builder(
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3, crossAxisSpacing: 4, mainAxisSpacing: 4
                          ),
                          itemCount: 9,
                          itemBuilder: (context, index) {
                            return GestureDetector(
                              onTap: () => _rotarColorManejoError(index, camaraState.coloresDetectados![index], camaraNotifier),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: camaraState.coloresDetectados![index],
                                  borderRadius: BorderRadius.circular(4)
                                ),
                                // Indicador visual para el centro fijo
                                child: index == 4 
                                    ? const Center(child: Icon(Icons.lock_outline, color: Colors.black54, size: 20)) 
                                    : null,
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Text(
                        "Toca un color para corregirlo si la IA falló", 
                        style: TextStyle(color: Colors.white70, fontSize: 16)
                      ),
                      const SizedBox(height: 48),
                      
                      // Botones de acción
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => camaraNotifier.limpiarLectura(),
                            icon: const Icon(Icons.refresh, color: Colors.white),
                            label: const Text("Reintentar", style: TextStyle(color: Colors.white, fontSize: 16)),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.white), 
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)
                            ),
                          ),
                          const SizedBox(width: 20),
                          FilledButton.icon(
                            onPressed: () async {
                              // Aceptamos y retornamos la matriz de 9 colores a la Pantalla Escáner
                              final coloresFinales = await camaraNotifier.aceptarLectura();
                              if (coloresFinales != null && context.mounted) {
                                context.pop(coloresFinales);
                              }
                            },
                            icon: const Icon(Icons.check_rounded, size: 24),
                            label: const Text("Aceptar", style: TextStyle(fontSize: 16)),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green, 
                              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
                            ),
                          ),
                        ],
                      )
                    ],
                  ),
                ),
              ),

            // 5. UI Superior y Botón de Captura (Ocultos durante la revisión o si hay error)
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
                    'Alinea la cuadrícula',
                    style: TextStyle(
                      color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold, 
                      shadows: [Shadow(color: Colors.black54, blurRadius: 4)]
                    ),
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
                            decoration: BoxDecoration(
                              shape: BoxShape.circle, 
                              border: Border.all(color: Colors.white, width: 4), 
                              color: Colors.white.withOpacity(0.2)
                            ),
                            child: Center(
                              child: Container(
                                width: 56, height: 56, 
                                decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white)
                              ),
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

  /// Permite rotar el color de un sticker manualmente si la IA se equivocó.
  /// Protege el centro (índice 4) para evitar corromper la orientación Kociemba.
  void _rotarColorManejoError(int index, Color colorActual, Camara3x3Notifier notifier) {
    // Regla matemática inquebrantable del cubo: El centro dicta la cara y es inamovible.
    if (index == 4) return; 

    final paleta = [Colors.white, Colors.yellow, Colors.red, Colors.orange, Colors.blue, Colors.green];
    int idxActual = paleta.indexOf(colorActual);
    Color colorSiguiente = (idxActual == -1 || idxActual == paleta.length - 1) ? paleta[0] : paleta[idxActual + 1];
    
    notifier.cambiarColorSticker(index, colorSiguiente);
  }
}