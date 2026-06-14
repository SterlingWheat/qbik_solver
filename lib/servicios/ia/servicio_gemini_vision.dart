import 'dart:async'; // NUEVO: Importante para manejar timeouts de red
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Servicio de Visión por Computadora en la nube utilizando la API de Gemini.
class ServicioGeminiVision {
  GenerativeModel? _model;
  bool _inicializado = false;
  
  // Definimos un tiempo máximo de espera razonable para inferencias de IA
  static const Duration _tiempoMaximoEspera = Duration(seconds: 15);

  ServicioGeminiVision() {
    _inicializarModelo();
  }

  void _inicializarModelo() {
    try {
      final apiKey = dotenv.env['GEMINI_API_KEY'];
      if (apiKey == null || apiKey.isEmpty) {
        debugPrint("❌ [GEMINI IA] Error: No se encontró la clave 'GEMINI_API_KEY' en el archivo .env");
        return;
      }

      _model = GenerativeModel(
        model: 'gemini-2.5-flash',
        apiKey: apiKey,
      );
      _inicializado = true;
      debugPrint("✅ [GEMINI IA] Servicio inicializado correctamente con gemini-2.5-flash.");
    } catch (e) {
      debugPrint("❌ [GEMINI IA] Error crítico al inicializar el cliente: $e");
    }
  }

  Future<List<Color>?> procesarFoto2x2(Uint8List bytesImagen) async {
    if (!_inicializado) {
      _inicializarModelo();
      if (!_inicializado) return null;
    }

    try {
      debugPrint("🚀 [GEMINI IA 2x2] Preparando imagen para enviar...");
      final imagenPart = DataPart('image/jpeg', bytesImagen);
      
      final promptTexto = """
      Analiza esta imagen recortada de una cara de un cubo Rubik 2x2.
      Identifica el color de las 4 pegatinas visibles.
      
      Reglas estrictas de salida:
      1. Devuelve ÚNICAMENTE un arreglo JSON.
      2. No uses etiquetas Markdown como ```json o ```.
      3. Solo texto plano con el formato: ["color1", "color2", "color3", "color4"]
      4. El orden es: [Superior-Izquierda, Superior-Derecha, Inferior-Izquierda, Inferior-Derecha].
      5. Valores permitidos exactos: "white", "red", "green", "yellow", "orange", "blue".
      """;

      final contenido = [Content.multi([imagenPart, TextPart(promptTexto)])];

      debugPrint("⏳ [GEMINI IA 2x2] Enviando petición a Google Servers...");
      
      // SOLUCIÓN: Envolvemos la petición en un timeout para evitar bloqueos infinitos
      final respuesta = await _model!.generateContent(contenido).timeout(
        _tiempoMaximoEspera,
        onTimeout: () {
          throw TimeoutException('La conexión con Gemini tardó demasiado tiempo.');
        },
      );
      
      final textoSalida = respuesta.text;

      if (textoSalida == null || textoSalida.isEmpty) return null;

      String textoLimpio = textoSalida.trim().replaceAll('```json', '').replaceAll('```', '').trim();
      final List<dynamic> coloresStr = jsonDecode(textoLimpio);
      
      if (coloresStr.length != 4) return null;

      List<Color> coloresMapeados = [];
      for (var item in coloresStr) {
        coloresMapeados.add(_mapearStringAColor(item.toString().toLowerCase().trim()));
      }

      return coloresMapeados;

    } on TimeoutException catch (e) {
      debugPrint("⏱️ [GEMINI IA 2x2] Timeout detectado: ${e.message}");
      return null; // El provider lo interpretará como error de lectura y liberará la UI
    } catch (e) {
      debugPrint("🚨 [GEMINI IA 2x2] Falla interna: $e");
      return null;
    }
  }

  Future<List<Color>?> procesarFoto3x3(Uint8List bytesImagen) async {
    if (!_inicializado) {
      _inicializarModelo();
      if (!_inicializado) return null;
    }

    try {
      debugPrint("🚀 [GEMINI IA 3x3] Preparando imagen para enviar...");
      final imagenPart = DataPart('image/jpeg', bytesImagen);
      
      final promptTexto = """
      Analiza esta imagen recortada de una cara de un cubo Rubik 3x3.
      Identifica el color de las 9 pegatinas visibles.
      
      Reglas estrictas de salida:
      1. Devuelve ÚNICAMENTE un arreglo JSON.
      2. No uses etiquetas Markdown como ```json o ```.
      3. Solo texto plano con el formato: ["color1", "color2", "color3", "color4", "color5", "color6", "color7", "color8", "color9"]
      4. El orden es por filas de arriba hacia abajo y de izquierda a derecha.
      5. Valores permitidos exactos: "white", "red", "green", "yellow", "orange", "blue".
      """;

      final contenido = [Content.multi([imagenPart, TextPart(promptTexto)])];

      debugPrint("⏳ [GEMINI IA 3x3] Enviando petición a Google Servers...");
      
      // SOLUCIÓN: Envolvemos la petición en un timeout para evitar bloqueos infinitos
      final respuesta = await _model!.generateContent(contenido).timeout(
        _tiempoMaximoEspera,
        onTimeout: () {
          throw TimeoutException('La conexión con Gemini tardó demasiado tiempo.');
        },
      );
      
      final textoSalida = respuesta.text;

      if (textoSalida == null || textoSalida.isEmpty) {
        return null;
      }

      String textoLimpio = textoSalida.trim().replaceAll('```json', '').replaceAll('```', '').trim();
      final List<dynamic> coloresStr = jsonDecode(textoLimpio);
      
      if (coloresStr.length != 9) return null;

      List<Color> coloresMapeados = [];
      for (var item in coloresStr) {
        coloresMapeados.add(_mapearStringAColor(item.toString().toLowerCase().trim()));
      }

      return coloresMapeados;

    } on TimeoutException catch (e) {
      debugPrint("⏱️ [GEMINI IA 3x3] Timeout detectado: ${e.message}");
      return null; // El provider lo interpretará como error de lectura y liberará la UI
    } catch (e) {
      debugPrint("🚨 [GEMINI IA 3x3] Falla interna: $e");
      return null;
    }
  }

  Color _mapearStringAColor(String colorStr) {
    switch (colorStr) {
      case 'white':  return Colors.white;
      case 'red':    return Colors.red;
      case 'green':  return Colors.green;
      case 'yellow': return Colors.yellow;
      case 'orange': return Colors.orange;
      case 'blue':   return Colors.blue;
      default:
        return Colors.white; 
    }
  }
}

// Provider de Solo Lectura para inyectar Gemini en la app
final geminiVisionProvider = Provider<ServicioGeminiVision>((ref) {
  return ServicioGeminiVision();
});