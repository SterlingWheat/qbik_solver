import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:get/get.dart';

/// Servicio de Visión Local (YOLOv8 + CNN) para detectar y clasificar colores.
///
/// IMPORTANTE — Preprocesamiento de modelos:
///   • Ambos modelos (YOLO y CNN) esperan píxeles en rango uint8 como float32
///     (valores 0.0 – 255.0). NO se divide por 255. El entrenamiento se realizó
///     con píxeles crudos, no normalizados al rango [0,1].
///   • YOLO output: coordenadas ya normalizadas [0,1], shape [1, 5, 8400].
///   • CNN  output: logits de 6 clases,  shape [1, 6].
///     Clases (orden alfabético en español):
///       0=amarillo 1=azul 2=blanco 3=naranja 4=rojo 5=verde
class ServicioIAVision extends GetxService {
  Interpreter? _yoloInterpreter;
  Interpreter? _cnnInterpreter;

  static const int _yoloSize = 640;
  static const int _cnnSize  = 64;

  // ─── Mapeo de índices a Color (orden alfabético español) ──────────────────
  static const List<Color> _etiquetasColores = [
    Colors.yellow,  // 0: amarillo
    Colors.blue,    // 1: azul
    Colors.white,   // 2: blanco
    Colors.orange,  // 3: naranja
    Colors.red,     // 4: rojo
    Colors.green,   // 5: verde
  ];

  static const List<String> _nombreColores = [
    'amarillo', 'azul', 'blanco', 'naranja', 'rojo', 'verde',
  ];

  // ─── Ciclo de vida ────────────────────────────────────────────────────────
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
      _yoloInterpreter = await Interpreter.fromAsset(
          'assets/models/yolo_cubos.tflite',
          options: opciones);
      _cnnInterpreter = await Interpreter.fromAsset(
          'assets/models/clasificador_colores.tflite',
          options: opciones);

      // ── Volcar shapes para verificar en logs ────────────────────────────
      final yoloIn  = _yoloInterpreter!.getInputTensor(0).shape;
      final yoloOut = _yoloInterpreter!.getOutputTensor(0).shape;
      final cnnIn   = _cnnInterpreter!.getInputTensor(0).shape;
      final cnnOut  = _cnnInterpreter!.getOutputTensor(0).shape;

      debugPrint('✅ [IA LOCAL] Modelos TFLite cargados correctamente.');
      debugPrint('   YOLO  entrada: $yoloIn   salida: $yoloOut');
      debugPrint('   CNN   entrada: $cnnIn    salida: $cnnOut');
      debugPrint('   ⚠️  Normalización: píxeles en rango 0-255 (sin dividir por 255).');
    } catch (e) {
      debugPrint('❌ [IA LOCAL] Error al cargar los modelos TFLite: $e');
    }
  }

  // ─── Punto de entrada público ─────────────────────────────────────────────
  /// Recibe los bytes JPEG de la imagen recortada (centro del encuadre) y
  /// devuelve la lista de [Color] en orden fila-por-fila de izquierda a derecha.
  Future<List<Color>?> procesarImagenEstatica(
      Uint8List bytesRecortados, {int tipoCubo = 3}) async {
    try {
      if (_yoloInterpreter == null || _cnnInterpreter == null) {
        await _inicializarModelos();
        if (_yoloInterpreter == null || _cnnInterpreter == null) return null;
      }

      img.Image? imagenCuadrada = img.decodeImage(bytesRecortados);
      if (imagenCuadrada == null) {
        debugPrint('❌ [IA LOCAL] No se pudo decodificar la imagen.');
        return null;
      }

      debugPrint(
          '📷 [IA LOCAL] Imagen recibida: ${imagenCuadrada.width}×${imagenCuadrada.height} px — cubo ${tipoCubo}x${tipoCubo}');

      final int maxPegatinas = tipoCubo == 3 ? 9 : 4;

      // ── FASE 1: Detección YOLO ───────────────────────────────────────────
      List<Rect> boxes = _ejecutarYOLO(imagenCuadrada, maxPegatinas);

      debugPrint('🔍 [YOLO] Pegatinas detectadas tras NMS: ${boxes.length} / $maxPegatinas');

      if (boxes.length != maxPegatinas) {
        debugPrint(
            '⚠️ [YOLO] Conteo incorrecto (${boxes.length}), se esperaban $maxPegatinas. '
            'Ajusta el umbral de confianza si ocurre frecuentemente.');
        return null;
      }

      // ── FASE 2: Ordenar cajas espacialmente ──────────────────────────────
      boxes = tipoCubo == 3 ? _ordenarCajas3x3(boxes) : _ordenarCajas2x2(boxes);

      // ── FASE 3: Clasificar color de cada sticker ─────────────────────────
      final List<Color> coloresDetectados = [];
      for (int i = 0; i < boxes.length; i++) {
        final Color color = _recortarYClasificarCNN(imagenCuadrada, boxes[i], i);
        coloresDetectados.add(color);
      }

      debugPrint(
          '🎨 [IA LOCAL] Colores finales: ${coloresDetectados.map(_colorANombre).toList()}');

      return coloresDetectados;
    } catch (e, st) {
      debugPrint('🚨 [IA LOCAL] Error interno: $e\n$st');
      return null;
    }
  }

  // ─── FASE 1: Detección YOLOv8 ────────────────────────────────────────────
  List<Rect> _ejecutarYOLO(img.Image imagen, int maxDetecciones) {
    // Redimensionar a 640×640
    final img.Image resized =
        img.copyResize(imagen, width: _yoloSize, height: _yoloSize);

    // ╔══════════════════════════════════════════════════════════════════════╗
    // ║  FIX CRÍTICO #1 — Normalización YOLO                                ║
    // ║  El modelo fue entrenado con píxeles uint8 como float32 (0–255).    ║
    // ║  NO se divide por 255. Enviar valores tal cual.                     ║
    // ╚══════════════════════════════════════════════════════════════════════╝
    final tensorEntrada = List.generate(
      1,
      (_) => List.generate(
        _yoloSize,
        (y) => List.generate(
          _yoloSize,
          (x) {
            final pixel = resized.getPixel(x, y);
            // Valores en rango [0, 255] — NO dividir por 255
            return [
              pixel.r.toDouble(),
              pixel.g.toDouble(),
              pixel.b.toDouble(),
            ];
          },
        ),
      ),
    );

    final outputShape = _yoloInterpreter!.getOutputTensor(0).shape;
    final int numFilas    = outputShape[1]; // 5  = [cx, cy, w, h, conf]
    final int numAnclas   = outputShape[2]; // 8400

    final tensorSalida = List.generate(
        1, (_) => List.generate(numFilas, (_) => List.filled(numAnclas, 0.0)));

    _yoloInterpreter!.run(tensorEntrada, tensorSalida);

    // ── Parseo de anclas ─────────────────────────────────────────────────
    // YOLO salida shape: [1, 5, 8400]
    //   fila 0 = cx  (normalizado 0-1, YA en coordenadas relativas)
    //   fila 1 = cy
    //   fila 2 = w
    //   fila 3 = h
    //   fila 4 = conf  (modelo de 1 sola clase: sticker)
    const double umbralConfianza = 0.40;
    final List<_YoloBox> detecciones = [];

    for (int i = 0; i < numAnclas; i++) {
      // Para modelos de 1 clase [cx,cy,w,h,conf] el score está en fila 4
      double maxConf = 0.0;
      for (int c = 4; c < numFilas; c++) {
        if (tensorSalida[0][c][i] > maxConf) maxConf = tensorSalida[0][c][i];
      }

      if (maxConf < umbralConfianza) continue;

      final double cx = tensorSalida[0][0][i];
      final double cy = tensorSalida[0][1][i];
      final double w  = tensorSalida[0][2][i];
      final double h  = tensorSalida[0][3][i];

      // ╔════════════════════════════════════════════════════════════════════╗
      // ║  FIX CRÍTICO #2 — Coordenadas YOLO ya normalizadas [0,1]          ║
      // ║  El modelo exporta cx/cy/w/h ya en fracción de la imagen.         ║
      // ║  NO dividir por _yoloSize (640). El código anterior dividía       ║
      // ║  valores ya normalizados, haciendo los boxes 640x más pequeños.   ║
      // ╚════════════════════════════════════════════════════════════════════╝
      detecciones.add(_YoloBox(
        rect: Rect.fromLTWH(cx - w / 2, cy - h / 2, w, h),
        score: maxConf,
      ));
    }

    debugPrint(
        '   [YOLO] Candidatos antes de NMS: ${detecciones.length} (umbral=$umbralConfianza)');

    final List<_YoloBox> filtradas = _aplicarNMS(detecciones, 0.4);

    // Tomar las N mejores
    filtradas.sort((a, b) => b.score.compareTo(a.score));
    final List<_YoloBox> mejores = filtradas.length > maxDetecciones
        ? filtradas.sublist(0, maxDetecciones)
        : filtradas;

    debugPrint(
        '   [YOLO] Tras NMS: ${filtradas.length}  →  top-$maxDetecciones: ${mejores.length}');
    for (int i = 0; i < mejores.length; i++) {
      final r = mejores[i].rect;
      debugPrint(
          '     box[$i]: cx=${(r.center.dx * 100).toStringAsFixed(1)}% '
          'cy=${(r.center.dy * 100).toStringAsFixed(1)}% '
          'w=${(r.width * 100).toStringAsFixed(1)}% '
          'h=${(r.height * 100).toStringAsFixed(1)}% '
          'conf=${mejores[i].score.toStringAsFixed(3)}');
    }

    return mejores.map((e) => e.rect).toList();
  }

  // ─── FASE 2 y 3: Extracción del sticker y clasificación CNN ──────────────
  Color _recortarYClasificarCNN(
      img.Image imagenOriginal, Rect boxNormalizado, int indiceSticker) {
    if (_cnnInterpreter == null) return Colors.white;

    // Reducir caja un 15 % por cada lado para ignorar el plástico negro del borde
    final double margenX = boxNormalizado.width  * 0.15;
    final double margenY = boxNormalizado.height * 0.15;
    final Rect boxAjustado = Rect.fromLTRB(
      boxNormalizado.left   + margenX,
      boxNormalizado.top    + margenY,
      boxNormalizado.right  - margenX,
      boxNormalizado.bottom - margenY,
    );

    // Coordenadas absolutas en píxeles de la imagen original
    int px = (boxAjustado.left   * imagenOriginal.width).round();
    int py = (boxAjustado.top    * imagenOriginal.height).round();
    int pw = (boxAjustado.width  * imagenOriginal.width).round();
    int ph = (boxAjustado.height * imagenOriginal.height).round();

    px = px.clamp(0, imagenOriginal.width  - 1);
    py = py.clamp(0, imagenOriginal.height - 1);
    pw = pw.clamp(1, imagenOriginal.width  - px);
    ph = ph.clamp(1, imagenOriginal.height - py);

    final img.Image sticker =
        img.copyCrop(imagenOriginal, x: px, y: py, width: pw, height: ph);
    final img.Image stickerResized =
        img.copyResize(sticker, width: _cnnSize, height: _cnnSize);

    // ─── Pixel medio del sticker para log de depuración ──────────────────
    double sumR = 0, sumG = 0, sumB = 0;
    int totalPx = 0;
    for (int y = 16; y < 48; y++) {       // región central 32×32
      for (int x = 16; x < 48; x++) {
        final p = stickerResized.getPixel(x, y);
        sumR += p.r;
        sumG += p.g;
        sumB += p.b;
        totalPx++;
      }
    }
    final int avgR = (sumR / totalPx).round();
    final int avgG = (sumG / totalPx).round();
    final int avgB = (sumB / totalPx).round();

    // ╔══════════════════════════════════════════════════════════════════════╗
    // ║  FIX CRÍTICO #3 — Normalización CNN                                 ║
    // ║  Igual que YOLO: el clasificador espera valores en [0, 255].        ║
    // ║  Antes el código hacía pixel.r / 255.0, lo que hacía que TODOS los  ║
    // ║  colores llegaran cerca de 0.0 y el modelo respondía siempre con    ║
    // ║  el sesgo dominante de la clase 4 (rojo). Fix: pasar los valores    ║
    // ║  crudos como double sin dividir.                                    ║
    // ╚══════════════════════════════════════════════════════════════════════╝
    final tensorEntrada = List.generate(
      1,
      (_) => List.generate(
        _cnnSize,
        (y) => List.generate(
          _cnnSize,
          (x) {
            final pixel = stickerResized.getPixel(x, y);
            // Valores en rango [0, 255] — NO dividir por 255
            return [
              pixel.r.toDouble(),
              pixel.g.toDouble(),
              pixel.b.toDouble(),
            ];
          },
        ),
      ),
    );

    final tensorSalida = List.generate(1, (_) => List.filled(6, 0.0));
    _cnnInterpreter!.run(tensorEntrada, tensorSalida);

    final List<double> logits = tensorSalida[0];

    // Softmax para probabilidades interpretables en logs
    final double maxLogit = logits.reduce((a, b) => a > b ? a : b);
    final List<double> expLogits = logits.map((v) => math.exp(v - maxLogit)).toList();
    final double sumExp = expLogits.reduce((a, b) => a + b);
    final List<double> probs = expLogits.map((v) => v / sumExp).toList();

    int indiceMejor = 0;
    double probMejor = probs[0];
    for (int i = 1; i < probs.length; i++) {
      if (probs[i] > probMejor) {
        probMejor = probs[i];
        indiceMejor = i;
      }
    }

    final String nombrePredicho = _nombreColores[indiceMejor];
    final String probStr =
        probs.asMap().entries.map((e) => '${_nombreColores[e.key]}=${(e.value * 100).toStringAsFixed(1)}%').join('  ');

    debugPrint(
        '   [CNN] sticker[$indiceSticker] '
        'avg_RGB=($avgR,$avgG,$avgB)  '
        '→ $nombrePredicho (${(probMejor * 100).toStringAsFixed(1)}%)  |  $probStr');

    return _etiquetasColores[indiceMejor];
  }

  // ─── Ordenación espacial ─────────────────────────────────────────────────
  List<Rect> _ordenarCajas3x3(List<Rect> boxes) {
    if (boxes.length != 9) return boxes;
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    final top = [boxes[0], boxes[1], boxes[2]]
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final mid = [boxes[3], boxes[4], boxes[5]]
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final bot = [boxes[6], boxes[7], boxes[8]]
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return [...top, ...mid, ...bot];
  }

  List<Rect> _ordenarCajas2x2(List<Rect> boxes) {
    if (boxes.length != 4) return boxes;
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    final top = [boxes[0], boxes[1]]
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    final bot = [boxes[2], boxes[3]]
      ..sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return [...top, ...bot];
  }

  // ─── NMS ─────────────────────────────────────────────────────────────────
  List<_YoloBox> _aplicarNMS(List<_YoloBox> cajas, double umbralIoU) {
    cajas.sort((a, b) => b.score.compareTo(a.score));
    final List<_YoloBox> seleccionadas = [];
    for (final caja in cajas) {
      bool superpuesta = false;
      for (final sel in seleccionadas) {
        if (_calcularIoU(caja.rect, sel.rect) > umbralIoU) {
          superpuesta = true;
          break;
        }
      }
      if (!superpuesta) seleccionadas.add(caja);
    }
    return seleccionadas;
  }

  double _calcularIoU(Rect a, Rect b) {
    final Rect inter = a.intersect(b);
    if (inter.width <= 0 || inter.height <= 0) return 0.0;
    final double areaInter = inter.width * inter.height;
    return areaInter / (a.width * a.height + b.width * b.height - areaInter);
  }

  // ─── Utilidad de nombres para logs ───────────────────────────────────────
  String _colorANombre(Color c) {
    if (c == Colors.yellow) return 'amarillo';
    if (c == Colors.blue)   return 'azul';
    if (c == Colors.white)  return 'blanco';
    if (c == Colors.orange) return 'naranja';
    if (c == Colors.red)    return 'rojo';
    if (c == Colors.green)  return 'verde';
    return 'desconocido';
  }
}

// ─── Clase auxiliar ───────────────────────────────────────────────────────
class _YoloBox {
  final Rect rect;
  final double score;
  const _YoloBox({required this.rect, required this.score});
}

// (fin del archivo)