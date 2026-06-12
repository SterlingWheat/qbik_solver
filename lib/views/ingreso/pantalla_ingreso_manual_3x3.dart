import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../rutas/rutas_app.dart';
import '../../providers/ingreso_manual_3x3_provider.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaIngresoManual3x3 extends ConsumerWidget {
  const PantallaIngresoManual3x3({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estadoIngreso = ref.watch(ingresoManual3x3Provider);
    final notifierIngreso = ref.read(ingresoManual3x3Provider.notifier);

    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Ingreso Manual 3x3'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
          onPressed: () => context.pop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cleaning_services_rounded),
            tooltip: 'Limpiar todo',
            onPressed: estadoIngreso.calculando ? null : () => notifierIngreso.limpiar(),
          ),
          IconButton(
            icon: const Icon(Icons.check_box_rounded),
            tooltip: 'Llenar resuelto',
            onPressed: estadoIngreso.calculando ? null : () => notifierIngreso.llenarResuelto(),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 16),
              
              // 1. DIBUJO DE LA CRUZ AMPLIPLIADA (Desarrollo Plano 3x3)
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
                              const SizedBox(width: 104), // Ajustado al nuevo ancho de cara (100 + 4 de margen)
                              _construirCara(0, estadoIngreso.pegatinas, notifierIngreso), // U (Blanco)
                              const SizedBox(width: 104),
                              const SizedBox(width: 104),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _construirCara(4, estadoIngreso.pegatinas, notifierIngreso), // L (Naranja)
                              _construirCara(2, estadoIngreso.pegatinas, notifierIngreso), // F (Verde)
                              _construirCara(1, estadoIngreso.pegatinas, notifierIngreso), // R (Rojo)
                              _construirCara(5, estadoIngreso.pegatinas, notifierIngreso), // B (Azul)
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 104),
                              _construirCara(3, estadoIngreso.pegatinas, notifierIngreso), // D (Amarillo)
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

              // 2. PALETA DE COLORES
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24.0),
                child: Wrap(
                  spacing: 16,
                  alignment: WrapAlignment.center,
                  children: IngresoManual3x3Notifier.paleta.map((color) {
                    final estaSeleccionado = estadoIngreso.colorSel == color;
                    final cantidadUsada = estadoIngreso.cantidad(color);
                    final estaAgotado = cantidadUsada >= 9;

                    return GestureDetector(
                      onTap: () => notifierIngreso.seleccionarColor(color),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: estaSeleccionado ? Colors.white : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: estaSeleccionado
                              ? [BoxShadow(color: color.withOpacity(0.6), blurRadius: 8, spreadRadius: 2)]
                              : [],
                        ),
                        child: estaAgotado
                            ? Icon(
                                Icons.check_rounded,
                                size: 22,
                                color: color == Colors.white || color == Colors.yellow
                                    ? Colors.black54
                                    : Colors.white70,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ),

              // 3. BOTÓN DE RESOLVER
              Padding(
                padding: const EdgeInsets.all(24.0),
                child: SizedBox(
                  width: double.infinity,
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: (estadoIngreso.calculando || !estadoIngreso.completo) ? null : () async {
                      try {
                        final reproductor = await notifierIngreso.resolver();
                        if (context.mounted) {
                          context.push(RutasApp.solucionPasos3x3, extra: reproductor);
                        }
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(e.toString().replaceAll('Exception: ', '')),
                              backgroundColor: Colors.red.shade800,
                            ),
                          );
                        }
                      }
                    },
                    icon: estadoIngreso.calculando 
                        ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                        : const Icon(Icons.memory_rounded),
                    label: Text(estadoIngreso.calculando ? 'Calculando...' : 'Resolver Cubo', style: const TextStyle(fontSize: 18)),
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

  // Método auxiliar para dibujar un bloque de 3x3 ampliado en la cruz
  Widget _construirCara(int indiceCara, List<Color?> pegatinas, IngresoManual3x3Notifier notifier) {
    final offset = indiceCara * 9;
    return Container(
      width: 100,  // Incrementado de 72 a 100 para mejor ergonomía táctil
      height: 100, // Incrementado de 72 a 100 para mejor ergonomía táctil
      margin: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Colors.black87,
        border: Border.all(color: Colors.black, width: 2.5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3, 
          crossAxisSpacing: 2.5, // Mayor separación visual entre stickers
          mainAxisSpacing: 2.5,
        ),
        itemCount: 9,
        itemBuilder: (context, i) {
          final indexAbsoluto = offset + i;
          final esCentro = i == 4;
          
          return GestureDetector(
            onTap: () {
              if (!esCentro) {
                notifier.pintar(indexAbsoluto);
              }
            },
            child: Container(
              decoration: BoxDecoration(
                color: pegatinas[indexAbsoluto] ?? Colors.grey.shade800,
                borderRadius: BorderRadius.circular(3),
              ),
              child: esCentro
                  ? const Center(child: Icon(Icons.lock_outline, size: 16, color: Colors.black54))
                  : null,
            ),
          );
        },
      ),
    );
  }
}