import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../modelos/estado_cubo_2x2.dart';
import '../../gestores/globales/gestor_configuracion.dart';
import '../../gestores/globales/gestor_voz.dart';

/// Controlador de estado convertido a ChangeNotifier para convivir
/// fluidamente con GoRouter al ser pasado como argumento (extra).
class GestorReproduccion2x2 extends ChangeNotifier {
  final Ref ref; // Inyectado para poder leer dependencias globales sin Get.find
  final EstadoCubo2x2 _estadoInicial;
  final List<String> algoritmoSolucion;
  
  late final List<EstadoCubo2x2> _historialEstados;

  int _pasoActual = 0;
  bool _estaReproduciendo = false;
  int _idReproduccionActual = 0; 

  GestorReproduccion2x2({
    required this.ref,
    required EstadoCubo2x2 estadoInicial,
    required this.algoritmoSolucion,
  }) : _estadoInicial = estadoInicial {
    _precalcularLineaDeTiempo();
  }

  @override
  void dispose() {
    _estaReproduciendo = false;
    _idReproduccionActual++;
    try {
      ref.read(vozProvider).detener();
    } catch (e) {
      // Ignorar si el gestor no está disponible
    }
    super.dispose();
  }

  void _precalcularLineaDeTiempo() {
    _historialEstados = [_estadoInicial];
    EstadoCubo2x2 estadoTemporal = _estadoInicial;

    for (String movimiento in algoritmoSolucion) {
      estadoTemporal = estadoTemporal.aplicarMovimiento(movimiento);
      _historialEstados.add(estadoTemporal);
    }
  }

  EstadoCubo2x2 get estadoActual => _historialEstados[_pasoActual];
  int get pasoActual => _pasoActual;
  int get totalPasos => algoritmoSolucion.length;
  bool get estaReproduciendo => _estaReproduciendo;

  String get movimientoActualStr {
    if (_pasoActual == 0) return "Inicio";
    return algoritmoSolucion[_pasoActual - 1];
  }

  Future<void> _narrarPasoActual() async {
    try {
      final configState = ref.read(configuracionProvider);
      if (configState.narracionVozActiva && _pasoActual > 0) {
        await ref.read(vozProvider).narrarMovimiento(movimientoActualStr);
      }
    } catch (e) {
      // Prevenir cuelgues
    }
  }

  void alternarReproduccion() {
    if (_estaReproduciendo) {
      pausar();
    } else {
      if (_pasoActual >= totalPasos) {
        _pasoActual = 0;
      }
      _reproducir();
    }
  }

  void _reproducir() async {
    _estaReproduciendo = true;
    _idReproduccionActual++;
    final int idCiclo = _idReproduccionActual; 
    notifyListeners(); // Reemplaza update()

    if (_pasoActual > 0) await _narrarPasoActual();

    while (_estaReproduciendo && _pasoActual < totalPasos && _idReproduccionActual == idCiclo) {
      await Future.delayed(const Duration(milliseconds: 400));
      if (!_estaReproduciendo || _idReproduccionActual != idCiclo) break;

      _pasoActual++;
      notifyListeners(); // Reemplaza update()

      final bool vozActiva = ref.read(configuracionProvider).narracionVozActiva;
      
      if (vozActiva) {
        await _narrarPasoActual();
      } else {
        await Future.delayed(const Duration(milliseconds: 1000));
      }
    }

    if (_pasoActual >= totalPasos && _idReproduccionActual == idCiclo) {
      pausar();
    }
  }

  void pausar() {
    _estaReproduciendo = false;
    _idReproduccionActual++; 
    
    try {
      ref.read(vozProvider).detener();
    } catch (e) {}
    
    notifyListeners(); 
  }

  void avanzar() {
    pausar(); 
    if (_pasoActual < totalPasos) {
      _pasoActual++;
      _narrarPasoActual(); 
      notifyListeners(); 
    }
  }

  void retroceder() {
    pausar(); 
    if (_pasoActual > 0) {
      _pasoActual--;
      _narrarPasoActual(); 
      notifyListeners(); 
    }
  }

  void saltarA(int paso) {
    pausar(); 
    if (paso >= 0 && paso <= totalPasos) {
      _pasoActual = paso;
      _narrarPasoActual(); 
      notifyListeners(); 
    }
  }
}