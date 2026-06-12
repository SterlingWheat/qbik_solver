import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../rutas/rutas_app.dart';
import '../../widgets/comunes/fondo_decorativo.dart';
import '../../widgets/comunes/tarjeta_metodo_ingreso.dart';

class PantallaSeleccionIngreso extends StatelessWidget {
  /// El tipo de cubo seleccionado recibido desde el menú principal (Ej: "Cubo 3x3" o "Cubo 2x2")
  final String tipoCubo;

  const PantallaSeleccionIngreso({
    super.key,
    required this.tipoCubo,
  });

  @override
  Widget build(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;
    final esCubo3x3 = tipoCubo == 'Cubo 3x3';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FondoDecorativo(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Barra superior personalizada
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 10.0),
              child: Row(
                children: [
                  IconButton(
                    icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
                    onPressed: () => context.pop(),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    tipoCubo,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: colorTexto,
                    ),
                  ),
                ],
              ),
            ),

            // Contenido central
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Elige el método de entrada',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: colorTexto,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Puedes escanear las caras con tu cámara usando nuestra IA o pintarlas manualmente.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14,
                        color: colorTexto.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(height: 40),

                    // Opción 1: Escáner Inteligente
                    TarjetaMetodoIngreso(
                      titulo: 'Escáner Inteligente',
                      descripcion: 'Toma fotos de las 6 caras del cubo. Nuestra IA reconocerá los colores al instante.',
                      icono: Icons.camera_enhance_rounded,
                      colorIcono: Theme.of(context).colorScheme.primary,
                      alPresionar: () {
                        if (esCubo3x3) {
                          context.push(RutasApp.escaner3x3);
                        } else {
                          context.push(RutasApp.escaner2x2);
                        }
                      },
                    ),
                    const SizedBox(height: 20),

                    // Opción 2: Ingreso Manual
                    TarjetaMetodoIngreso(
                      titulo: 'Ingreso Manual',
                      descripcion: 'Selecciona los colores de la paleta virtual y pinta el desarrollo plano del cubo.',
                      icono: Icons.palette_rounded,
                      colorIcono: Colors.teal,
                      alPresionar: () {
                        if (esCubo3x3) {
                          context.push(RutasApp.ingresoManual3x3);
                        } else {
                          context.push(RutasApp.ingresoManual2x2);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}