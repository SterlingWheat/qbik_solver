import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart'; // Sustituye a Get
import '../../widgets/comunes/tarjeta_menu_animada.dart';
import '../../widgets/comunes/fondo_decorativo.dart';

class PantallaMenuPrincipal extends StatelessWidget {
  const PantallaMenuPrincipal({super.key});

  @override
  Widget build(BuildContext context) {
    // Detectamos el tema de forma 100% nativa en Flutter
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTextoPrincipal = esOscuro ? Colors.white : const Color(0xFF0F172A);
    final colorTextoSecundario = esOscuro ? Colors.white.withOpacity(0.7) : const Color(0xFF475569);

    return Scaffold(
      backgroundColor: Colors.transparent, 
      body: FondoDecorativo(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bienvenido,',
                    style: TextStyle(fontSize: 16, color: colorTextoSecundario),
                  ),
                  Text(
                    '¿Qué resolveremos hoy?',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: colorTextoPrincipal),
                  ),
                ],
              ),
            ),
            
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final double anchoTarjeta = (constraints.maxWidth - 20) / 2;
                    final double altoTarjeta = anchoTarjeta / 0.85; 

                    return SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: anchoTarjeta, height: altoTarjeta,
                                child: TarjetaMenuAnimada(
                                  indice: 0, titulo: 'Cubo 3x3', icono: Icons.grid_on_rounded,
                                  // Pasamos argumentos usando 'extra' en GoRouter
                                  alPresionar: () => context.push('/seleccion-ingreso', extra: 'Cubo 3x3'),
                                ),
                              ),
                              const SizedBox(width: 20),
                              SizedBox(
                                width: anchoTarjeta, height: altoTarjeta,
                                child: TarjetaMenuAnimada(
                                  indice: 1, titulo: 'Cubo 2x2', icono: Icons.grid_view_rounded,
                                  alPresionar: () => context.push('/seleccion-ingreso', extra: 'Cubo 2x2'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20), 

                          Row(
                            children: [
                              SizedBox(
                                width: anchoTarjeta, height: altoTarjeta,
                                child: TarjetaMenuAnimada(
                                  indice: 2, titulo: 'Cronómetro', icono: Icons.timer_outlined,
                                  alPresionar: () => context.push('/cronometro'),
                                ),
                              ),
                              const SizedBox(width: 20),
                              SizedBox(
                                width: anchoTarjeta, height: altoTarjeta,
                                child: TarjetaMenuAnimada(
                                  indice: 3, titulo: 'Estadísticas', icono: Icons.insights_rounded,
                                  alPresionar: () => context.push('/estadisticas'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: anchoTarjeta, height: altoTarjeta,
                                child: TarjetaMenuAnimada(
                                  indice: 4, titulo: 'Configuración', icono: Icons.settings_outlined,
                                  alPresionar: () => context.push('/configuracion'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24), 
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}