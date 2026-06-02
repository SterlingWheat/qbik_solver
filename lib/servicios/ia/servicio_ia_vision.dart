import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:get/get.dart';

/// Servicio de Visión Local (YOLOv8 + CNN) para detectar y clasificar colores.
class ServicioIAVision extends GetxService {
  Interpreter? _yoloInterpreter;
  Interpreter? _cnnInterpreter;

  static const int _yoloSize = 640; 
  static const int _cnnSize = 64;   

  // Mapeo de colores ordenado alfabéticamente
  static const List<Color> _etiquetasColores = [
    Colors.yellow,  // 0: amarillo
    Colors.blue,    // 1: azul
    Colors.white,   // 2: blanco
    Colors.orange,  // 3: naranja
    Colors.red,     // 4: rojo
    Colors.green,   // 5: verde
  ];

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
      debugPrint("✅ Modelos TFLite cargados correctamente.");
    } catch (e) {
      debugPrint("❌ Error al cargar los modelos TFLite: $e");
    }
  }

  /// PROCESO ESTÁTICO: Recibe la foto, el tipo de cubo (2 o 3) y devuelve los colores ordenados.
  /// Por defecto lo dejamos en 3 para tus pruebas actuales.
  Future<List<Color>?> procesarImagenEstatica(Uint8List bytesRecortados, {int tipoCubo = 3}) async {
    try {
      if (_yoloInterpreter == null || _cnnInterpreter == null) {
        await _inicializarModelos();
        if (_yoloInterpreter == null || _cnnInterpreter == null) return null;
      }

      img.Image? imagenCuadrada = img.decodeImage(bytesRecortados);
      if (imagenCuadrada == null) return null;

      int maxPegatinas = tipoCubo == 3 ? 9 : 4;

      // 1. Ejecutar YOLO para encontrar las piezas (pasamos el límite)
      List<Rect> boxes = _ejecutarYOLO(imagenCuadrada, maxPegatinas);
      
      if (boxes.length != maxPegatinas) {
        debugPrint("⚠️ YOLO detectó ${boxes.length} pegatinas, pero se esperaban $maxPegatinas.");
        return null; // Fallo de detección
      }

      // 2. Ordenar las cajas espacialmente según el tipo de cubo
      if (tipoCubo == 3) {
        boxes = _ordenarCajas3x3(boxes);
      } else {
        boxes = _ordenarCajas2x2(boxes);
      }

      // 3. Ejecutar CNN para extraer el color de cada caja
      List<Color> coloresDetectados = [];
      for (Rect box in boxes) {
        Color color = _recortarYClasificarCNN(imagenCuadrada, box);
        coloresDetectados.add(color);
      }

      return coloresDetectados;

    } catch (e, stacktrace) {
      debugPrint("🚨 Error interno IA Local: $e\n$stacktrace");
      return null;
    }
  }

  /// FASE 1: Detección con YOLOv8
  List<Rect> _ejecutarYOLO(img.Image imagenCentro, int maxDetecciones) {
    img.Image imagenRedimensionada = img.copyResize(imagenCentro, width: _yoloSize, height: _yoloSize);

    var tensorEntrada = List.generate(1, (i) => List.generate(_yoloSize, (y) => List.generate(_yoloSize, (x) {
      final pixel = imagenRedimensionada.getPixel(x, y);
      return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
    })));

    final outputShape = _yoloInterpreter!.getOutputTensor(0).shape; 
    final int numCoordenadasYClases = outputShape[1]; 
    final int numAnclas = outputShape[2]; 

    var tensorSalida = List.generate(1, (i) => List.generate(numCoordenadasYClases, (j) => List.filled(numAnclas, 0.0)));

    _yoloInterpreter!.run(tensorEntrada, tensorSalida);

    List<_YoloBox> detecciones = [];
    
    // NOTA: Si en el 3x3 no te detecta las 9 pegatinas, puedes bajar este 0.40 a 0.30
    double umbralConfianza = 0.40; 

    for (int i = 0; i < numAnclas; i++) {
      double maximaConfianza = 0.0;
      for (int c = 4; c < numCoordenadasYClases; c++) {
        if (tensorSalida[0][c][i] > maximaConfianza) {
          maximaConfianza = tensorSalida[0][c][i];
        }
      }

      if (maximaConfianza > umbralConfianza) { 
        double cx = tensorSalida[0][0][i];
        double cy = tensorSalida[0][1][i];
        double w = tensorSalida[0][2][i];
        double h = tensorSalida[0][3][i];

        detecciones.add(_YoloBox(
          rect: Rect.fromLTWH((cx - w/2) / _yoloSize, (cy - h/2) / _yoloSize, w / _yoloSize, h / _yoloSize),
          score: maximaConfianza,
        ));
      }
    }

    detecciones = _aplicarNMS(detecciones, 0.4);

    detecciones.sort((a, b) => b.score.compareTo(a.score));
    if (detecciones.length > maxDetecciones) {
      detecciones = detecciones.sublist(0, maxDetecciones);
    }

    return detecciones.map((e) => e.rect).toList();
  }

  /// FASE 2: Extracción de Color utilizando la CNN mejorada (Recorte central)
  Color _recortarYClasificarCNN(img.Image imagenOriginal, Rect boxNormalizado) {
    if (_cnnInterpreter == null) return Colors.white;

    // 🔥 MEJORA DE COLOR: Reducir el cuadro un 15% por cada lado para ignorar el plástico negro del borde
    // y evitar los reflejos blancos de luz en las esquinas de los stickers.
    double margenX = boxNormalizado.width * 0.15;
    double margenY = boxNormalizado.height * 0.15;
    
    Rect boxAjustado = Rect.fromLTRB(
      boxNormalizado.left + margenX,
      boxNormalizado.top + margenY,
      boxNormalizado.right - margenX,
      boxNormalizado.bottom - margenY,
    );

    // 1. Calcular coordenadas absolutas con la caja ajustada
    int px = (boxAjustado.left * imagenOriginal.width).round();
    int py = (boxAjustado.top * imagenOriginal.height).round();
    int pw = (boxAjustado.width * imagenOriginal.width).round();
    int ph = (boxAjustado.height * imagenOriginal.height).round();

    px = px.clamp(0, imagenOriginal.width - 1);
    py = py.clamp(0, imagenOriginal.height - 1);
    pw = pw.clamp(1, imagenOriginal.width - px);
    ph = ph.clamp(1, imagenOriginal.height - py);

    // 2. Extraer el centro puro del sticker
    img.Image pegatinaCruda = img.copyCrop(imagenOriginal, x: px, y: py, width: pw, height: ph);

    // 3. Redimensionar para la CNN
    img.Image pegatinaResized = img.copyResize(pegatinaCruda, width: _cnnSize, height: _cnnSize);

    // 4. Inferencia
    var tensorEntrada = List.generate(1, (i) => List.generate(_cnnSize, (y) => List.generate(_cnnSize, (x) {
      final pixel = pegatinaResized.getPixel(x, y);
      return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
    })));

    var tensorSalida = List.generate(1, (i) => List.filled(6, 0.0));
    _cnnInterpreter!.run(tensorEntrada, tensorSalida);

    List<double> probabilidades = tensorSalida[0];
    int indiceMejorClase = 0;
    double maximaProbabilidad = probabilidades[0];
    
    for (int i = 1; i < probabilidades.length; i++) {
      if (probabilidades[i] > maximaProbabilidad) {
        maximaProbabilidad = probabilidades[i];
        indiceMejorClase = i;
      }
    }

    return _etiquetasColores[indiceMejorClase];
  }

  /// ORDENACIÓN PARA 3X3 (9 Cajas: 3 filas de 3)
  List<Rect> _ordenarCajas3x3(List<Rect> boxes) {
    if (boxes.length != 9) return boxes;

    // 1. Ordenar de arriba hacia abajo
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));

    // 2. Dividir en las 3 filas correspondientes
    List<Rect> filaSuperior = [boxes[0], boxes[1], boxes[2]];
    List<Rect> filaMedio = [boxes[3], boxes[4], boxes[5]];
    List<Rect> filaInferior = [boxes[6], boxes[7], boxes[8]];

    // 3. Ordenar cada fila de izquierda a derecha
    filaSuperior.sort((a, b) => a.center.dx.compareTo(b.center.dx));
    filaMedio.sort((a, b) => a.center.dx.compareTo(b.center.dx));
    filaInferior.sort((a, b) => a.center.dx.compareTo(b.center.dx));

    return [...filaSuperior, ...filaMedio, ...filaInferior];
  }

  /// ORDENACIÓN PARA 2X2
  List<Rect> _ordenarCajas2x2(List<Rect> boxes) {
    if (boxes.length != 4) return boxes;
    boxes.sort((a, b) => a.center.dy.compareTo(b.center.dy));
    List<Rect> filaSuperior = [boxes[0], boxes[1]];
    List<Rect> filaInferior = [boxes[2], boxes[3]];
    filaSuperior.sort((a, b) => a.center.dx.compareTo(b.center.dx));
    filaInferior.sort((a, b) => a.center.dx.compareTo(b.center.dx));
    return [...filaSuperior, ...filaInferior];
  }

  // --- MÉTODOS NMS (Iguales) ---
  List<_YoloBox> _aplicarNMS(List<_YoloBox> cajas, double umbralIoU) {
    cajas.sort((a, b) => b.score.compareTo(a.score));
    List<_YoloBox> seleccionadas = [];
    for (var cajaActual in cajas) {
      bool superpuesta = false;
      for (var seleccionada in seleccionadas) {
        if (_calcularIoU(cajaActual.rect, seleccionada.rect) > umbralIoU) {
          superpuesta = true; break;
        }
      }
      if (!superpuesta) seleccionadas.add(cajaActual);
    }
    return seleccionadas;
  }

  double _calcularIoU(Rect a, Rect b) {
    Rect interseccion = a.intersect(b);
    if (interseccion.width < 0 || interseccion.height < 0) return 0.0;
    double areaInterseccion = interseccion.width * interseccion.height;
    return areaInterseccion / ((a.width * a.height) + (b.width * b.height) - areaInterseccion);
  }
}

class _YoloBox {
  final Rect rect;
  final double score;
  _YoloBox({required this.rect, required this.score});
}