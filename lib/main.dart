import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

// Importamos los providers globales de configuración inicial
import 'providers/router_provider.dart';
import 'providers/tema_provider.dart';

void main() async {
  // 1. Obligatorio antes de ejecutar código asíncrono
  WidgetsFlutterBinding.ensureInitialized();

  // 2. Cargamos las variables de entorno para Gemini
  try {
    await dotenv.load(fileName: ".env");
  } catch (e) {
    debugPrint("❌ Error al cargar .env: $e");
  }

  // 3. Ejecutamos la app envuelta en el Scope de Riverpod
  runApp(const ProviderScope(child: MyApp())); 
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escuchamos activamente el enrutador y el estado del tema
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'App Cubo',
      debugShowCheckedModeBanner: false,
      
      theme: ThemeData.light(useMaterial3: true), 
      darkTheme: ThemeData.dark(useMaterial3: true),
      themeMode: themeMode, 

      // Inyectamos la configuración de GoRouter
      routerConfig: router,
    );
  }
}