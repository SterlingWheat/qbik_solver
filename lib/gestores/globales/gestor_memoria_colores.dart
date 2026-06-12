import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

class RegistroColor {
  final double h;
  final double s;
  final double v;
  final int predicted;
  final int corrected;
  final int timestamp;

  RegistroColor({
    required this.h,
    required this.s,
    required this.v,
    required this.predicted,
    required this.corrected,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'h': h, 's': s, 'v': v,
        'predicted': predicted,
        'corrected': corrected,
        'timestamp': timestamp,
      };

  factory RegistroColor.fromJson(Map<String, dynamic> json) => RegistroColor(
        h: (json['h'] as num).toDouble(),
        s: (json['s'] as num).toDouble(),
        v: (json['v'] as num).toDouble(),
        predicted: (json['predicted'] as num).toInt(),
        corrected: (json['corrected'] as num).toInt(),
        timestamp: (json['timestamp'] as num).toInt(),
      );
}

/// Gestor de Memoria convertido en Notifier inmutable
class GestorMemoriaColores extends Notifier<List<RegistroColor>> {
  bool _inicializado = false;

  @override
  List<RegistroColor> build() {
    // Disparamos la carga asíncrona al inicializar
    _cargarMemoria();
    return []; // Retorna lista vacía inicialmente hasta que el disco termine de leer
  }

  Future<void> _cargarMemoria() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/memoria_colores_offline.json');
      if (await file.exists()) {
        final contenido = await file.readAsString();
        final List<dynamic> jsonList = jsonDecode(contenido);
        
        List<RegistroColor> registrosCargados = [];
        int cargados = 0;
        
        for (var item in jsonList) {
          try {
            registrosCargados.add(RegistroColor.fromJson(item));
            cargados++;
          } catch (e) {
            debugPrint("[MEMORY_LOAD] Error saltado en registro individual: $e");
          }
        }
        
        // Actualizamos el estado con los datos recuperados
        state = registrosCargados;
        debugPrint("[MEMORY_LOAD] Éxito: $cargados registros cargados en RAM.");
      } else {
        debugPrint("[MEMORY_LOAD] Archivo no existe. Iniciando memoria limpia.");
      }
      _inicializado = true;
    } catch (e) {
      debugPrint("🚨 [MEMORY_LOAD] Fallo crítico cargando persistencia: $e");
    }
  }

  Future<void> _guardarMemoria() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/memoria_colores_offline.json');
      
      // Mantenemos solo los últimos 2000 registros para no saturar memoria
      if (state.length > 2000) {
        state = state.sublist(state.length - 2000);
      }

      final jsonStr = jsonEncode(state.map((e) => e.toJson()).toList());
      await file.writeAsString(jsonStr);
      debugPrint("[MEMORY_SAVE] Archivo JSON actualizado con éxito. Total registros: ${state.length}");
    } catch (e) {
      debugPrint("🚨 [MEMORY_SAVE] Error guardando en disco: $e");
    }
  }

  void guardarCorreccion(double h, double s, double v, int predicho, int corregido) {
    final nuevoRegistro = RegistroColor(
      h: h, s: s, v: v, 
      predicted: predicho, 
      corrected: corregido, 
      timestamp: DateTime.now().millisecondsSinceEpoch
    );
    
    // Inmutabilidad: Creamos una nueva lista incluyendo el nuevo registro
    state = [...state, nuevoRegistro];
    
    debugPrint("[MEMORY_SAVE] Nuevo aprendizaje en RAM: HSV(${h.toStringAsFixed(1)}, ${s.toStringAsFixed(2)}, ${v.toStringAsFixed(2)}) | Orig=$predicho -> Corr=$corregido");
    _guardarMemoria();
  }

  List<double> obtenerVotosKNN(double h, double s, double v) {
    if (state.isEmpty || !_inicializado) {
      return List.filled(6, 0.0);
    }

    var distancias = state.map((registro) {
      double d = _calcularDistanciaHSV(h, s, v, registro.h, registro.s, registro.v);
      return MapEntry(registro, d);
    }).toList();

    const double UMBRAL_DISTANCIA = 0.25; 
    var vecinosCercanos = distancias.where((d) => d.value <= UMBRAL_DISTANCIA).toList();

    if (vecinosCercanos.isEmpty) {
      debugPrint("[MEMORY_MATCH] 0 coincidencias (Distancia > $UMBRAL_DISTANCIA). Memoria inactiva para este sticker.");
      return List.filled(6, 0.0);
    }

    vecinosCercanos.sort((a, b) => a.value.compareTo(b.value));
    var vecinos = vecinosCercanos.take(5).toList();

    for (var v in vecinos) {
      debugPrint("[MEMORY_MATCH] Vecino encontrado -> Voto=${v.key.corrected} | Distancia=${v.value.toStringAsFixed(3)}");
    }

    List<double> votos = List.filled(6, 0.0);
    double sumaPesos = 0.0;

    for (var vecino in vecinos) {
      double peso = 1.0 / (vecino.value + 0.001); 
      votos[vecino.key.corrected] += peso;
      sumaPesos += peso;
    }

    if (sumaPesos > 0) {
      for (int i = 0; i < 6; i++) {
        votos[i] /= sumaPesos;
      }
    }

    debugPrint("[MEMORY_VOTE] Arreglo normalizado: $votos");
    return votos;
  }

  double _calcularDistanciaHSV(double h1, double s1, double v1, double h2, double s2, double v2) {
    double dh = (h1 - h2).abs();
    if (dh > 180.0) dh = 360.0 - dh;
    dh = dh / 180.0; 

    double pesoMatiz = math.min(s1, s2); 
    dh *= pesoMatiz;

    double ds = (s1 - s2).abs();
    double dv = (v1 - v2).abs();

    return math.sqrt((dh * dh) + (ds * ds) + (dv * dv));
  }
}

// Declaración del Provider (Global, ya que la memoria es persistente)
final memoriaColoresProvider = NotifierProvider<GestorMemoriaColores, List<RegistroColor>>(GestorMemoriaColores.new);