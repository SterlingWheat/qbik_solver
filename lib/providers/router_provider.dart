import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

// Importamos todas las vistas
import '../views/core/pantalla_bienvenida.dart';
import '../views/core/pantalla_menu_principal.dart';
import '../views/core/pantalla_configuracion.dart';
import '../views/herramientas/pantalla_cronometro.dart';
import '../views/herramientas/pantalla_estadisticas.dart';
import '../views/ingreso/pantalla_seleccion_ingreso.dart';
import '../views/ingreso/pantalla_ingreso_manual_2x2.dart';
import '../views/ingreso/pantalla_ingreso_manual_3x3.dart';
import '../views/ingreso/pantalla_escaner_2x2.dart';
import '../views/ingreso/pantalla_camara_2x2.dart';
import '../views/ingreso/pantalla_escaner_3x3.dart';
import '../views/ingreso/pantalla_camara_3x3.dart';
import '../views/solucion/pantalla_solucion_pasos_2x2.dart';
import '../views/solucion/pantalla_solucion_pasos_3x3.dart';

// Importamos los gestores que se pasan como argumentos y las rutas
import '../gestores/cubo_2x2/gestor_reproduccion_2x2.dart';
import '../gestores/cubo_3x3/gestor_reproduccion_3x3.dart';
import '../rutas/rutas_app.dart';

/// Llave global para el navegador (Útil en GoRouter 17+ para diálogos sin context)
final rootNavigatorKey = GlobalKey<NavigatorState>();

/// Provider global que expone la configuración de GoRouter.
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RutasApp.bienvenida,
    routes: [
      GoRoute(
        path: RutasApp.bienvenida,
        builder: (context, state) => const PantallaBienvenida(),
      ),
      GoRoute(
        path: RutasApp.menuPrincipal,
        builder: (context, state) => const PantallaMenuPrincipal(),
      ),
      GoRoute(
        path: RutasApp.seleccionIngreso,
        builder: (context, state) {
          final tipoCubo = state.extra as String? ?? 'Cubo 3x3';
          return PantallaSeleccionIngreso(tipoCubo: tipoCubo);
        },
      ),
      GoRoute(
        path: RutasApp.configuracion,
        builder: (context, state) => const PantallaConfiguracion(),
      ),
      GoRoute(
        path: RutasApp.cronometro,
        builder: (context, state) => const PantallaCronometro(),
      ),
      GoRoute(
        path: RutasApp.estadisticas,
        builder: (context, state) => const PantallaEstadisticas(),
      ),
      GoRoute(
        path: RutasApp.ingresoManual2x2,
        builder: (context, state) => const PantallaIngresoManual2x2(),
      ),
      GoRoute(
        path: RutasApp.ingresoManual3x3,
        builder: (context, state) => const PantallaIngresoManual3x3(),
      ),
      GoRoute(
        path: RutasApp.escaner2x2,
        builder: (context, state) => const PantallaEscaner2x2(),
      ),
      GoRoute(
        path: RutasApp.camara2x2,
        builder: (context, state) {
          // Ya no pedimos el parámetro nombreCara
          return const PantallaCamara2x2();
        },
      ),
      GoRoute(
        path: RutasApp.escaner3x3,
        builder: (context, state) => const PantallaEscaner3x3(),
      ),
      GoRoute(
        path: RutasApp.camara3x3,
        builder: (context, state) {
          // Ya no pedimos el parámetro nombreCara
          return const PantallaCamara3x3();
        },
      ),
      GoRoute(
        path: RutasApp.solucionPasos2x2,
        builder: (context, state) {
          final gestor = state.extra as GestorReproduccion2x2;
          // Pasamos la variable correctamente al parámetro 'reproductor'
          return PantallaSolucionPasos2x2(reproductor: gestor);
        },
      ),
      GoRoute(
        path: RutasApp.solucionPasos3x3,
        builder: (context, state) {
          final gestor = state.extra as GestorReproduccion3x3;
          // Pasamos la variable correctamente al parámetro 'reproductor'
          return PantallaSolucionPasos3x3(reproductor: gestor);
        },
      ),
    ],
  );
});