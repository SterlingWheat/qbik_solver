import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart'; // Sustituye a Get
import '../../rutas/rutas_app.dart';
import '../../widgets/comunes/fondo_decorativo.dart';
import '../../widgets/comunes/logo_animado.dart';
import '../../servicios/solvers/solver_service.dart';

class PantallaBienvenida extends StatefulWidget {
  const PantallaBienvenida({super.key});

  @override
  State<PantallaBienvenida> createState() => _PantallaBienvenidaState();
}

class _PantallaBienvenidaState extends State<PantallaBienvenida> {
  String _mensajeEstado = "Iniciando QBIK IA...";
  bool _huboError = false;

  @override
  void initState() {
    super.initState();
    _arrancarMotorNativo();
  }

  Future<void> _arrancarMotorNativo() async {
    setState(() {
      _mensajeEstado = "Cargando motor de IA nativo...";
    });

    bool exito = await SolverService.init();

    if (exito) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        // Enrutamiento nativo con GoRouter
        context.go(RutasApp.menuPrincipal);
      }
    } else {
      if (mounted) {
        setState(() {
          _huboError = true;
          _mensajeEstado = "Error crítico: No se pudo iniciar el motor del solver.";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FondoDecorativo(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const LogoAnimado(),
              const SizedBox(height: 40),
              
              if (!_huboError)
                const CircularProgressIndicator(color: Colors.white)
              else
                const Icon(Icons.error_outline, color: Colors.red, size: 50),
                
              const SizedBox(height: 20),
              
              Text(
                _mensajeEstado,
                style: TextStyle(
                  color: _huboError ? Colors.redAccent : Colors.white70,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}