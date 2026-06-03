import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Importaciones con la estructura de carpetas del proyecto
import 'gestores/globales/gestor_configuracion.dart';
import 'gestores/globales/gestor_estadisticas.dart';
import 'gestores/globales/gestor_memoria_colores.dart'; // NUEVO IMPORT
import 'servicios/ia/servicio_ia_vision.dart';
import 'servicios/ia/servicio_gemini_vision.dart';
import 'gestores/globales/gestor_voz.dart';
import 'rutas/rutas_app.dart';
import 'rutas/paginas_app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await dotenv.load(fileName: ".env");
    debugPrint("✅ Variables de entorno cargadas correctamente.");
  } catch (e) {
    debugPrint("🚨 Error al cargar el archivo de entorno .env: $e");
  }

  // 🔥 INYECCIÓN DE LA MEMORIA LOCAL DE COLORES
  Get.put(GestorMemoriaColores());

  Get.put(ServicioIAVision()); 
  Get.put(ServicioGeminiVision());
  Get.put(GestorVoz());

  Get.put(GestorConfiguracion());
  Get.put(GestorEstadisticas());
  
  runApp(const AplicacionCubo());
}

class AplicacionCubo extends StatelessWidget {
  const AplicacionCubo({super.key});

  @override
  Widget build(BuildContext context) {
    final gestorConfig = Get.find<GestorConfiguracion>();

    return Obx(() {
      return GetMaterialApp(
        title: 'QBIK IA',
        debugShowCheckedModeBanner: false,
        themeMode: gestorConfig.esTemaOscuro.value ? ThemeMode.dark : ThemeMode.light,
        theme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.light,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, brightness: Brightness.light),
        ),
        darkTheme: ThemeData(
          useMaterial3: true,
          brightness: Brightness.dark,
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple, brightness: Brightness.dark),
        ),
        initialRoute: RutasApp.bienvenida,
        getPages: PaginasApp.paginas,
      );
    });
  }
}