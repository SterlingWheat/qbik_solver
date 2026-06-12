import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../rutas/rutas_app.dart';
import '../../providers/ingreso_manual_2x2_provider.dart';
import '../../gestores/cubo_2x2/gestor_ingreso_2x2.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaIngresoManual2x2 extends ConsumerWidget {
  const PantallaIngresoManual2x2({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estadoIngreso = ref.watch(gestorIngreso2x2Provider);
    final notifierIngreso = ref.read(gestorIngreso2x2Provider.notifier);
    
    final estaCalculando = ref.watch(ingresoManual2x2Provider);
    final notifierCalculo = ref.read(ingresoManual2x2Provider.notifier);

    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Ingreso Manual 2x2'),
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
            onPressed: estaCalculando ? null : () => notifierIngreso.limpiarTodo(),
          ),
          IconButton(
            icon: const Icon(Icons.check_box_rounded),
            tooltip: 'Llenar resuelto',
            onPressed: estaCalculando ? null : () => notifierIngreso.llenarResuelto(),
          ),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 16),
              
              // 1. DIBUJO DE LA CRUZ AMPLIADA (Desarrollo Plano 2x2)
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal, // Permite scroll a los lados si la pantalla es estrecha
                    physics: const BouncingScrollPhysics(),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 104), // Ajustado al nuevo ancho de 100 + márgenes
                              _construirCara(0, estadoIngreso.pegatinas, notifierIngreso), // U
                              const SizedBox(width: 104),
                              const SizedBox(width: 104),
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _construirCara(4, estadoIngreso.pegatinas, notifierIngreso), // L
                              _construirCara(2, estadoIngreso.pegatinas, notifierIngreso), // F
                              _construirCara(1, estadoIngreso.pegatinas, notifierIngreso), // R
                              _construirCara(5, estadoIngreso.pegatinas, notifierIngreso), // B
                            ],
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox(width: 104),
                              _construirCara(3, estadoIngreso.pegatinas, notifierIngreso), // D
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
                  children: [
                    Colors.white, Colors.red, Colors.green,
                    Colors.yellow, Colors.orange, Colors.blue
                  ].map((color) {
                    final estaSeleccionado = estadoIngreso.colorSeleccionado == color;
                    // En un cubo 2x2, hay exactamente 4 pegatinas por color
                    final cantidadUsada = estadoIngreso.pegatinas.where((c) => c == color).length;
                    final estaAgotado = cantidadUsada >= 4;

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
                    onPressed: (estaCalculando || !notifierIngreso.estaCompleto()) ? null : () async {
                      try {
                        final reproductor = await notifierCalculo.ejecutarResolucion();
                        if (context.mounted) {
                          context.push(RutasApp.solucionPasos2x2, extra: reproductor);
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

  // Método auxiliar para dibujar un bloque ampliado de 2x2
  Widget _construirCara(int indiceCara, List<Color?> pegatinas, GestorIngreso2x2 notifier) {
    final offset = indiceCara * 4;
    return Container(
      width: 100, // Incrementado de 60 a 100
      height: 100, // Incrementado de 60 a 100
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
          crossAxisCount: 2, 
          crossAxisSpacing: 3, // Ligera mayor separación visual
          mainAxisSpacing: 3,
        ),
        itemCount: 4,
        itemBuilder: (context, i) {
          final indexAbsoluto = offset + i;
          return GestureDetector(
            onTap: () => notifier.pintarPegatina(indexAbsoluto),
            child: Container(
              decoration: BoxDecoration(
                color: pegatinas[indexAbsoluto] ?? Colors.grey.shade800,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          );
        },
      ),
    );
  }
}