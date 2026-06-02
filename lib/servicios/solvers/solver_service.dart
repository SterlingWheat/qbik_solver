import 'dart:convert';
import 'package:flutter/services.dart';

/// Clase de datos para estructurar la respuesta del motor nativo
class SolveResult {
  final bool valid;
  final bool solved;
  final List<String> moves;
  final String error;

  SolveResult({
    required this.valid,
    required this.solved,
    required this.moves,
    required this.error,
  });

  /// Factory para construir el objeto de forma segura desde el JSON crudo
  factory SolveResult.fromJson(Map<String, dynamic> json) {
    return SolveResult(
      valid: json['valid'] ?? false,
      solved: json['solved'] ?? false,
      // Convertimos explícitamente cada elemento a String para evitar errores de tipo
      moves: List<String>.from(json['moves'] ?? []),
      error: json['error'] ?? '',
    );
  }
}

class SolverService {
  // El nombre del canal DEBE ser exactamente igual al definido en MainActivity.kt
  static const MethodChannel _channel = MethodChannel('com.qbikia.solver/native');

  /// Inicializa el motor nativo. Debe llamarse UNA VEZ durante el arranque de la app.
  static Future<bool> init() async {
    try {
      final bool? result = await _channel.invokeMethod<bool>('initSolver');
      return result ?? false;
    } on PlatformException catch (e) {
      print("Error inicializando solver nativo: ${e.message}");
      return false;
    }
  }

  /// Envía el estado del cubo a C++ y devuelve la solución.
  /// [cubeState] debe ser un string de exactamente 54 caracteres (U R F D L B).
  static Future<SolveResult> solveCube(String cubeState) async {
    try {
      // Invocamos a Kotlin, que a su vez invoca a C++
      final String? jsonResponse = await _channel.invokeMethod<String>('solveCube', {
        'cubeState': cubeState,
        'maxMoves': 25,
        'timeoutMs': 5000,
      });

      if (jsonResponse != null) {
        // Dart parsea el JSON a un Map de forma rapidísima
        final Map<String, dynamic> jsonMap = jsonDecode(jsonResponse);
        return SolveResult.fromJson(jsonMap);
      } else {
        return SolveResult(
          valid: false, 
          solved: false, 
          moves: [], 
          error: "La respuesta nativa fue nula",
        );
      }
    } on PlatformException catch (e) {
      // Si Kotlin o C++ lanzan un error y lo atrapamos en MainActivity
      return SolveResult(
        valid: false,
        solved: false,
        moves: [],
        error: "Error del sistema nativo: ${e.message}",
      );
    } catch (e) {
      // Si el JSON viene malformado o hay un error inesperado en Dart
      return SolveResult(
        valid: false,
        solved: false,
        moves: [],
        error: "Error interno procesando respuesta: $e",
      );
    }
  }
}