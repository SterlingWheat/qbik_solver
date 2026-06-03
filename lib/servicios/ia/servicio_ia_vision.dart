import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:get/get.dart';
import '../../gestores/globales/gestor_memoria_colores.dart'; 

class ServicioIAVision extends GetxService {
  Interpreter? _yoloInterpreter;
  Interpreter? _cnnInterpreter;

  static const int _yoloSize = 640;
  static const int _cnnSize  = 64;

  // 🔥 SOLUCIÓN FASE 5: Rebalanceo de Autoridad (Centralizado y Configurable).
  // La memoria obtiene el 50% del peso para poder anular combinaciones incorrectas de CNN y HSV.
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

  static const List<String> _nombreColores = [
    'amarillo', 'azul', 'blanco', 'naranja', 'rojo', 'verde',
  ];

  final List<HSVColor> _hsvCache = [];

  @override
  void onInit() {
    super.onInit();
    _inicializarModelos();
  }

  @override
  void onClose() {
    _yoloInterpreter?.close();
    _cnnInterpreter?.close();
    super.onClose();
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

      img.Image? imagenCuadrada = img.decodeImage(bytesRecortados);
      if (imagenCuadrada == null) return null;

      final int maxPegatinas = tipoCubo == 3 ? 9 : 4;
      _hsvCache.clear(); 

      List<Rect> boxes = _ejecutarYOLO(imagenCuadrada, maxPegatinas);
      if (boxes.length != maxPegatinas) return null;

      boxes = tipoCubo == 3 ? _ordenarCajas3x3(boxes) : _ordenarCajas2x2(boxes);
      final gestorMemoria = Get.find<GestorMemoriaColores>();
      final List<Color> coloresDetectados = [];

      for (int i = 0; i < boxes.length; i++) {
        debugPrint('\n========== STICKER [$i] ==========');
        
        final stickerResized = _recortarSticker(imagenCuadrada, boxes[i]);
        final hsv = _calcularHSVMedio(stickerResized);
        _hsvCache.add(hsv);

        List<double> probsCNN = _obtenerProbabilidadesCNN(stickerResized);
        List<double> probsHSV = _obtenerProbabilidadesHSV(hsv);
        List<double> probsMem = gestorMemoria.obtenerVotosKNN(hsv.hue, hsv.saturation, hsv.value);

        bool usaMemoria = probsMem.any((p) => p > 0);
        
        // Si no hay coincidencias de memoria, CNN y HSV retoman el 100% del peso proporcionalmente
        double wT = usaMemoria ? _pesoTFLite : _pesoTFLite + (_pesoMemory * 0.6); // 0.30 -> 0.60
        double wH = usaMemoria ? _pesoHSV : _pesoHSV + (_pesoMemory * 0.4);       // 0.20 -> 0.40
        double wM = usaMemoria ? _pesoMemory : 0.0;

        debugPrint('[FUSION] Pesos aplicados -> CNN:$wT, HSV:$wH, KNN:$wM');

        List<double> fusion = List.filled(6, 0.0);
        for(int c = 0; c < 6; c++) {
          fusion[c] = (probsCNN[c] * wT) + (probsHSV[c] * wH) + (probsMem[c] * wM);
          debugPrint('[FUSION] ${_nombreColores[c].padRight(8)} | CNN:${probsCNN[c].toStringAsFixed(2)} | HSV:${probsHSV[c].toStringAsFixed(2)} | KNN:${probsMem[c].toStringAsFixed(2)} => Total:${fusion[c].toStringAsFixed(3)}');
        }

        int bestIdx = 0;
        for(int c = 1; c < 6; c++) {
          if (fusion[c] > fusion[bestIdx]) bestIdx = c;
        }

        coloresDetectados.add(_etiquetasColores[bestIdx]);
        debugPrint('[FINAL_COLOR] GANADOR: ${_nombreColores[bestIdx].toUpperCase()}');
      }

      return coloresDetectados;
    } catch (e, st) {
      debugPrint('🚨 [IA LOCAL] Error interno: $e\n$st');
      return null;
    }
  }

  void registrarCorrecciones(List<Color> originales, List<Color> corregidos) {
    if (_hsvCache.length != originales.length) return;
    
    final gestorMemoria = Get.find<GestorMemoriaColores>();
    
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

  HSVColor _calcularHSVMedio(img.Image sticker) {
    double sumR = 0, sumG = 0, sumB = 0;
    int total = 0;
    for (int y = 16; y < 48; y++) {
      for (int x = 16; x < 48; x++) {
        final p = sticker.getPixel(x, y);
        sumR += p.r; sumG += p.g; sumB += p.b;
        total++;
      }
    }
    return HSVColor.fromColor(Color.fromRGBO(
      (sumR / total).round().clamp(0, 255),
      (sumG / total).round().clamp(0, 255),
      (sumB / total).round().clamp(0, 255),
      1.0
    ));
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
      
      // 🔥 SOLUCIÓN: Suavizado termodinámico. El +0.10 evita que HSV lance probabilidades "tercas" del 99%.
      double invDist = 1.0 / (dist + 0.10); 
      distanciasInversas.add(invDist);
      suma += invDist;
    }
    return distanciasInversas.map((v) => v / suma).toList();
  }

  List<double> _obtenerProbabilidadesCNN(img.Image stickerResized) {
    final tensorEntrada = List.generate(1, (_) => List.generate(_cnnSize, (y) => List.generate(_cnnSize, (x) {
      final p = stickerResized.getPixel(x, y);
      return [p.r.toDouble(), p.g.toDouble(), p.b.toDouble()];
    })));

    final tensorSalida = List.generate(1, (_) => List.filled(6, 0.0));
    _cnnInterpreter!.run(tensorEntrada, tensorSalida);

    final List<double> logits = tensorSalida[0];
    final double maxLogit = logits.reduce((a, b) => a > b ? a : b);
    
    // 🔥 SOLUCIÓN: Temperature Scaling aplicado a la CNN (temp = 1.8). 
    // Obliga al modelo a admitir un margen de duda, permitiendo a la Memoria anularlo si es necesario.
    double temperature = 1.8;
    final List<double> expLogits = logits.map((v) => math.exp((v - maxLogit) / temperature)).toList();
    final double sumExp = expLogits.reduce((a, b) => a + b);
    
    return expLogits.map((v) => v / sumExp).toList();
  }

  img.Image _recortarSticker(img.Image imagenOriginal, Rect boxNormalizado) {
    final double mx = boxNormalizado.width * 0.15;
    final double my = boxNormalizado.height * 0.15;
    final Rect box = Rect.fromLTRB(boxNormalizado.left + mx, boxNormalizado.top + my, boxNormalizado.right - mx, boxNormalizado.bottom - my);

    int px = (box.left * imagenOriginal.width).round().clamp(0, imagenOriginal.width - 1);
    int py = (box.top * imagenOriginal.height).round().clamp(0, imagenOriginal.height - 1);
    int pw = (box.width * imagenOriginal.width).round().clamp(1, imagenOriginal.width - px);
    int ph = (box.height * imagenOriginal.height).round().clamp(1, imagenOriginal.height - py);

    return img.copyResize(img.copyCrop(imagenOriginal, x: px, y: py, width: pw, height: ph), width: _cnnSize, height: _cnnSize);
  }

  List<Rect> _ejecutarYOLO(img.Image imagen, int maxDetecciones) {
    final img.Image resized = img.copyResize(imagen, width: _yoloSize, height: _yoloSize);
    final tensorEntrada = List.generate(1, (_) => List.generate(_yoloSize, (y) => List.generate(_yoloSize, (x) {
      final pixel = resized.getPixel(x, y);
      return [pixel.r.toDouble(), pixel.g.toDouble(), pixel.b.toDouble()];
    })));

    final outputShape = _yoloInterpreter!.getOutputTensor(0).shape;
    final tensorSalida = List.generate(1, (_) => List.generate(outputShape[1], (_) => List.filled(outputShape[2], 0.0)));
    _yoloInterpreter!.run(tensorEntrada, tensorSalida);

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