import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart'; // Importante para compute()
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gestores/globales/gestor_memoria_colores.dart';

// ============================================================================
// FUNCIONES AISLADAS (ISOLATES) - FUERA DE LA CLASE
// Todo el procesamiento matemático pesado de píxeles ocurre aquí,
// garantizando que la UI (Spinner, gestos, cámara) nunca se congele.
// ============================================================================

class ResultadoYoloData {
  final List<List<List<List<double>>>> tensor;
  ResultadoYoloData(this.tensor);
}

ResultadoYoloData? aislarPreprocesamientoYolo(Uint8List bytes) {
  final img.Image? imagen = img.decodeImage(bytes);
  if (imagen == null) return null;

  final resized = img.copyResize(imagen, width: 640, height: 640);
  
  // Este bucle de 409,600 iteraciones era el culpable del ANR original.
  final tensor = List.generate(1, (_) => List.generate(640, (y) => List.generate(640, (x) {
    final pixel = resized.getPixel(x, y);
    return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
  })));

  return ResultadoYoloData(tensor);
}

class PayloadStickers {
  final Uint8List bytes;
  final List<List<double>> boxesNormalizados; // [left, top, right, bottom]
  PayloadStickers(this.bytes, this.boxesNormalizados);
}

class DatosStickerExtraido {
  final double h, s, v; // Componentes matemáticos puros (Seguro para Isolates sin dart:ui)
  final List<List<List<List<double>>>> tensorCnn;
  DatosStickerExtraido(this.h, this.s, this.v, this.tensorCnn);
}

List<DatosStickerExtraido>? aislarPreprocesamientoStickers(PayloadStickers payload) {
  final img.Image? imagen = img.decodeImage(payload.bytes);
  if (imagen == null) return null;

  final List<DatosStickerExtraido> resultados = [];

  for (final boxArray in payload.boxesNormalizados) {
    final Rect boxNormalizado = Rect.fromLTRB(boxArray[0], boxArray[1], boxArray[2], boxArray[3]);
    
    // Recorte del núcleo del sticker (evita bordes negros)
    final double mx = boxNormalizado.width * 0.15;
    final double my = boxNormalizado.height * 0.15;
    final Rect box = Rect.fromLTRB(
      boxNormalizado.left + mx, boxNormalizado.top + my, 
      boxNormalizado.right - mx, boxNormalizado.bottom - my
    );

    int px = (box.left * imagen.width).round().clamp(0, imagen.width - 1);
    int py = (box.top * imagen.height).round().clamp(0, imagen.height - 1);
    int pw = (box.width * imagen.width).round().clamp(1, imagen.width - px);
    int ph = (box.height * imagen.height).round().clamp(1, imagen.height - py);

    final stickerOriginal = img.copyCrop(imagen, x: px, y: py, width: pw, height: ph);
    final stickerResized = img.copyResize(stickerOriginal, width: 64, height: 64);

    // 1. Calcular color medio (Iterando zona central 16..48)
    double sumR = 0, sumG = 0, sumB = 0;
    int total = 0;
    for (int y = 16; y < 48; y++) {
      for (int x = 16; x < 48; x++) {
        final p = stickerResized.getPixel(x, y);
        sumR += p.r; sumG += p.g; sumB += p.b;
        total++;
      }
    }
    
    int r = (sumR / total).round().clamp(0, 255);
    int g = (sumG / total).round().clamp(0, 255);
    int b = (sumB / total).round().clamp(0, 255);
    
    // Matemática pura de conversión a HSV (Seguro contra crashes de librería)
    final double rNorm = r / 255.0;
    final double gNorm = g / 255.0;
    final double bNorm = b / 255.0;
    final double maxColor = math.max(rNorm, math.max(gNorm, bNorm));
    final double minColor = math.min(rNorm, math.min(gNorm, bNorm));
    final double delta = maxColor - minColor;
    
    double hue = 0.0;
    if (delta != 0) {
      if (maxColor == rNorm) {
        hue = 60 * (((gNorm - bNorm) / delta) % 6);
      } else if (maxColor == gNorm) {
        hue = 60 * (((bNorm - rNorm) / delta) + 2);
      } else {
        hue = 60 * (((rNorm - gNorm) / delta) + 4);
      }
    }
    if (hue < 0) hue += 360.0;
    double saturation = maxColor == 0 ? 0 : delta / maxColor;

    // 2. Calcular Tensor CNN
    final tensor = List.generate(1, (_) => List.generate(64, (y) => List.generate(64, (x) {
      final p = stickerResized.getPixel(x, y);
      return [p.r.toDouble(), p.g.toDouble(), p.b.toDouble()];
    })));

    resultados.add(DatosStickerExtraido(hue, saturation, maxColor, tensor));
  }

  return resultados;
}

// ============================================================================
// SERVICIO PRINCIPAL DE IA
// ============================================================================

class ServicioIAVision {
  final Ref ref;
  Interpreter? _yoloInterpreter;
  Interpreter? _cnnInterpreter;

  static const double _pesoTFLite = 0.30;
  static const double _pesoHSV    = 0.20;
  static const double _pesoMemory = 0.50;

  final List<HSVColor> _centroidesHSV = [
    const HSVColor.fromAHSV(1.0, 60.0, 0.8, 0.9),  // 0: amarillo
    const HSVColor.fromAHSV(1.0, 210.0, 0.8, 0.7), // 1: azul
    const HSVColor.fromAHSV(1.0, 0.0, 0.1, 0.9),   // 2: blanco
    const HSVColor.fromAHSV(1.0, 25.0, 0.9, 0.9),  // 3: naranja
    const HSVColor.fromAHSV(1.0, 0.0, 0.9, 0.8),   // 4: rojo
    const HSVColor.fromAHSV(1.0, 120.0, 0.8, 0.6), // 5: verde
  ];

  static const List<Color> _etiquetasColores = [
    Colors.yellow, Colors.blue, Colors.white,
    Colors.orange, Colors.red, Colors.green,
  ];

  final List<HSVColor> _hsvCache = [];

  ServicioIAVision(this.ref) {
    _inicializarModelos();
  }

  void dispose() {
    _yoloInterpreter?.close();
    _cnnInterpreter?.close();
  }

  Future<void> _inicializarModelos() async {
    try {
      final opciones = InterpreterOptions()..threads = 4;
      _yoloInterpreter = await Interpreter.fromAsset('assets/models/yolo_cubos.tflite', options: opciones);
      _cnnInterpreter = await Interpreter.fromAsset('assets/models/clasificador_colores.tflite', options: opciones);
    } catch (e) {
      debugPrint('❌ [IA LOCAL] Error al cargar modelos TFLite: $e');
    }
  }

  Future<List<Color>?> procesarImagenEstatica(Uint8List bytesRecortados, {int tipoCubo = 3}) async {
    try {
      if (_yoloInterpreter == null || _cnnInterpreter == null) {
        await _inicializarModelos();
        if (_yoloInterpreter == null || _cnnInterpreter == null) return null;
      }

      final int maxPegatinas = tipoCubo == 3 ? 9 : 4;
      _hsvCache.clear(); 

      // 1. Despachar generación de tensores al worker thread
      final yoloData = await compute(aislarPreprocesamientoYolo, bytesRecortados);
      if (yoloData == null) return null;

      // 2. Ejecutar YOLO en el hilo principal (Es ultrarrápido porque TFLite es código C++)
      final outputShape = _yoloInterpreter!.getOutputTensor(0).shape;
      final tensorSalidaYolo = List.generate(1, (_) => List.generate(outputShape[1], (_) => List.filled(outputShape[2], 0.0)));
      _yoloInterpreter!.run(yoloData.tensor, tensorSalidaYolo);

      List<Rect> boxes = _parsearCajasYOLO(tensorSalidaYolo, outputShape, maxPegatinas);
      if (boxes.length != maxPegatinas) return null;

      boxes = tipoCubo == 3 ? _ordenarCajas3x3(boxes) : _ordenarCajas2x2(boxes);
      
      // 3. Despachar recorte de stickers y preparación de CNN al worker thread
      final payload = PayloadStickers(bytesRecortados, boxes.map((b) => [b.left, b.top, b.right, b.bottom]).toList());
      final datosStickers = await compute(aislarPreprocesamientoStickers, payload);
      
      if (datosStickers == null || datosStickers.length != boxes.length) return null;

      final gestorMemoria = ref.read(memoriaColoresProvider.notifier);
      final List<Color> coloresDetectados = [];

      // 4. Inferencia final y fusión estadística
      for (int i = 0; i < datosStickers.length; i++) {
        final ds = datosStickers[i];
        final hsvColor = HSVColor.fromAHSV(1.0, ds.h, ds.s, ds.v);
        _hsvCache.add(hsvColor);

        // Inferencia CNN (Rápida en hilo principal)
        final tensorSalidaCnn = List.generate(1, (_) => List.filled(6, 0.0));
        _cnnInterpreter!.run(ds.tensorCnn, tensorSalidaCnn);
        
        List<double> probsCNN = _calcularSoftmaxCNN(tensorSalidaCnn[0]);
        List<double> probsHSV = _obtenerProbabilidadesHSV(hsvColor);
        List<double> probsMem = gestorMemoria.obtenerVotosKNN(ds.h, ds.s, ds.v);

        bool usaMemoria = probsMem.any((p) => p > 0);
        
        double wT = usaMemoria ? _pesoTFLite : _pesoTFLite + (_pesoMemory * 0.6); 
        double wH = usaMemoria ? _pesoHSV : _pesoHSV + (_pesoMemory * 0.4);       
        double wM = usaMemoria ? _pesoMemory : 0.0;

        List<double> fusion = List.filled(6, 0.0);
        int bestIdx = 0;
        
        for(int c = 0; c < 6; c++) {
          fusion[c] = (probsCNN[c] * wT) + (probsHSV[c] * wH) + (probsMem[c] * wM);
          if (c > 0 && fusion[c] > fusion[bestIdx]) bestIdx = c;
        }

        coloresDetectados.add(_etiquetasColores[bestIdx]);
      }

      return coloresDetectados;
    } catch (e, st) {
      debugPrint('🚨 [IA LOCAL] Error interno: $e\n$st');
      return null;
    }
  }

  void registrarCorrecciones(List<Color> originales, List<Color> corregidos) {
    if (_hsvCache.length != originales.length) return;
    
    final gestorMemoria = ref.read(memoriaColoresProvider.notifier);
    
    for (int i = 0; i < originales.length; i++) {
      if (originales[i] != corregidos[i]) {
        int predIdx = _etiquetasColores.indexOf(originales[i]);
        int corrIdx = _etiquetasColores.indexOf(corregidos[i]);
        
        if (predIdx != -1 && corrIdx != -1) {
          gestorMemoria.guardarCorreccion(
            _hsvCache[i].hue, 
            _hsvCache[i].saturation, 
            _hsvCache[i].value, 
            predIdx, 
            corrIdx
          );
        }
      }
    }
  }

  List<double> _obtenerProbabilidadesHSV(HSVColor hsv) {
    List<double> distanciasInversas = [];
    double suma = 0.0;
    for (var centroide in _centroidesHSV) {
      double dh = (hsv.hue - centroide.hue).abs();
      if (dh > 180) dh = 360 - dh;
      dh = dh / 180.0;
      dh *= hsv.saturation * centroide.saturation; 
      double ds = (hsv.saturation - centroide.saturation).abs();
      double dv = (hsv.value - centroide.value).abs();
      double dist = math.sqrt((dh*dh) + (ds*ds) + (dv*dv));
      
      double invDist = 1.0 / (dist + 0.10); 
      distanciasInversas.add(invDist);
      suma += invDist;
    }
    return distanciasInversas.map((v) => v / suma).toList();
  }

  List<double> _calcularSoftmaxCNN(List<double> logits) {
    final double maxLogit = logits.reduce((a, b) => a > b ? a : b);
    double temperature = 1.8;
    final List<double> expLogits = logits.map((v) => math.exp((v - maxLogit) / temperature)).toList();
    final double sumExp = expLogits.reduce((a, b) => a + b);
    return expLogits.map((v) => v / sumExp).toList();
  }

  List<Rect> _parsearCajasYOLO(List<List<List<double>>> tensorSalida, List<int> outputShape, int maxDetecciones) {
    final List<_YoloBox> detecciones = [];
    for (int i = 0; i < outputShape[2]; i++) {
      double maxConf = 0.0;
      for (int c = 4; c < outputShape[1]; c++) {
        if (tensorSalida[0][c][i] > maxConf) maxConf = tensorSalida[0][c][i];
      }
      if (maxConf >= 0.40) {
        final double cx = tensorSalida[0][0][i];
        final double cy = tensorSalida[0][1][i];
        final double w  = tensorSalida[0][2][i];
        final double h  = tensorSalida[0][3][i];
        detecciones.add(_YoloBox(rect: Rect.fromLTWH(cx - w / 2, cy - h / 2, w, h), score: maxConf));
      }
    }
    
    detecciones.sort((a, b) => b.score.compareTo(a.score));
    final List<_YoloBox> seleccionadas = [];
    for (final caja in detecciones) {
      bool superpuesta = false;
      for (final sel in seleccionadas) {
        final Rect inter = caja.rect.intersect(sel.rect);
        if (inter.width > 0 && inter.height > 0) {
          final double areaInter = inter.width * inter.height;
          if ((areaInter / (caja.rect.width * caja.rect.height + sel.rect.width * sel.rect.height - areaInter)) > 0.4) {
            superpuesta = true; break;
          }
        }
      }
      if (!superpuesta) seleccionadas.add(caja);
    }
    return (seleccionadas.length > maxDetecciones ? seleccionadas.sublist(0, maxDetecciones) : seleccionadas).map((e) => e.rect).toList();
  }

  List<Rect> _ordenarCajas3x3(List<Rect> boxes) {
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    final top = [boxes[0], boxes[1], boxes[2]]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final mid = [boxes[3], boxes[4], boxes[5]]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final bot = [boxes[6], boxes[7], boxes[8]]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return [...top, ...mid, ...bot];
  }

  List<Rect> _ordenarCajas2x2(List<Rect> boxes) {
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    final top = [boxes[0], boxes[1]]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final bot = [boxes[2], boxes[3]]..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return [...top, ...bot];
  }
}

class _YoloBox {
  final Rect rect;
  final double score;
  const _YoloBox({required this.rect, required this.score});
}

// Declaración del Provider para Inyectar en cualquier parte de la app
final iaVisionProvider = Provider<ServicioIAVision>((ref) {
  final servicio = ServicioIAVision(ref);
  ref.onDispose(() => servicio.dispose());
  return servicio;
});