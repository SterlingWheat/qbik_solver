import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:get/get.dart';

class ServicioIAVision extends GetxService {
  Interpreter? _yoloInterpreter;
  static const int _yoloSize = 640;

  // 🔴 AQUÍ ESTÁ TU ORDEN EXACTO DEL DATA.YAML DE ROBOFLOW 🔴
  static const List<Color> _etiquetasYolo = [
    Colors.blue, // 0: blue
    Colors.green, // 1: green
    Colors.orange, // 2: orange
    Colors.red, // 3: red
    Colors.white, // 4: white
    Colors.yellow, // 5: yellow
  ];

  @override
  void onInit() {
    super.onInit();
    _inicializarModelos();
  }

  @override
  void onClose() {
    _yoloInterpreter?.close();
    super.onClose();
  }

  Future<void> _inicializarModelos() async {
    try {
      final opciones = InterpreterOptions()..threads = 4;
      _yoloInterpreter = await Interpreter.fromAsset(
        'assets/models/yolo_cubos.tflite', // Asegúrate de que el archivo nuevo se llame así
        options: opciones,
      );
    } catch (e) {
      debugPrint("Error al cargar YOLO local: $e");
    }
  }

  // ==========================================
  // PROCESAMIENTO 2x2
  // ==========================================
  Future<List<Color>?> procesarImagenEstatica(Uint8List bytesRecortados) async {
    return _procesar(bytesRecortados, 4);
  }

  // ==========================================
  // PROCESAMIENTO 3x3
  // ==========================================
  Future<List<Color>?> procesarImagen3x3(Uint8List bytesRecortados) async {
    return _procesar(bytesRecortados, 9);
  }

  // ==========================================
  // Lógica unificada para extraer colores con IA
  // ==========================================
  Future<List<Color>?> _procesar(Uint8List bytes, int piezasEsperadas) async {
    try {
      if (_yoloInterpreter == null) await _inicializarModelos();
      img.Image? imagen = img.decodeImage(bytes);
      if (imagen == null) return null;

      // 1. YOLO nos da las cajas y EL COLOR AL MISMO TIEMPO
      List<_YoloBox> detecciones = _ejecutarYOLO(imagen);

      detecciones.sort((a, b) => b.score.compareTo(a.score));
      if (detecciones.length > piezasEsperadas) {
        detecciones = detecciones.sublist(0, piezasEsperadas);
      }
      if (detecciones.length != piezasEsperadas) return null;

      // 2. Ordenamos las cajas espacialmente
      List<_YoloBox> cajasOrdenadas = piezasEsperadas == 4
          ? _ordenarCajas2x2(detecciones)
          : _ordenarCajas3x3(detecciones);

      // 3. 🔴 ADIÓS MATEMÁTICA, HOLA IA: Simplemente leemos la clase detectada
      List<Color> colores = [];
      for (var caja in cajasOrdenadas) {
        colores.add(_etiquetasYolo[caja.clase]);
      }

      return colores;
    } catch (e) {
      return null;
    }
  }

  // ==========================================
  // LÓGICA DE DETECCIÓN YOLO
  // ==========================================
  List<_YoloBox> _ejecutarYOLO(img.Image imagenCentro) {
    img.Image imgResized = img.copyResize(
      imagenCentro,
      width: _yoloSize,
      height: _yoloSize,
    );

    var tensorEntrada = List.generate(
      1,
      (i) => List.generate(
        _yoloSize,
        (y) => List.generate(_yoloSize, (x) {
          final pixel = imgResized.getPixel(x, y);
          return [pixel.r / 255.0, pixel.g / 255.0, pixel.b / 255.0];
        }),
      ),
    );

    final shape = _yoloInterpreter!.getOutputTensor(0).shape;
    var tensorSalida = List.generate(
      1,
      (i) => List.generate(shape[1], (j) => List.filled(shape[2], 0.0)),
    );

    _yoloInterpreter!.run(tensorEntrada, tensorSalida);

    List<_YoloBox> detecciones = [];
    for (int i = 0; i < shape[2]; i++) {
      double maxConf = 0.0;
      int mejorClase = 0;

      // 🔴 AQUÍ YOLO LEE LA CLASE (EL COLOR)
      for (int c = 4; c < shape[1]; c++) {
        if (tensorSalida[0][c][i] > maxConf) {
          maxConf = tensorSalida[0][c][i];
          mejorClase = c - 4; // Esto devuelve un número del 0 al 5
        }
      }

      if (maxConf > 0.40) {
        double cx = tensorSalida[0][0][i], cy = tensorSalida[0][1][i];
        double w = tensorSalida[0][2][i], h = tensorSalida[0][3][i];
        detecciones.add(
          _YoloBox(
            rect: Rect.fromLTWH(
              (cx - w / 2) / _yoloSize,
              (cy - h / 2) / _yoloSize,
              w / _yoloSize,
              h / _yoloSize,
            ),
            score: maxConf,
            clase: mejorClase, // Guardamos la identidad del color
          ),
        );
      }
    }
    return _aplicarNMS(detecciones, 0.4);
  }

  // ==========================================
  // ORDENAMIENTO ESPACIAL
  // ==========================================
  List<_YoloBox> _ordenarCajas2x2(List<_YoloBox> boxes) {
    boxes.sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
    List<_YoloBox> f1 = [boxes[0], boxes[1]]
      ..sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
    List<_YoloBox> f2 = [boxes[2], boxes[3]]
      ..sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
    return [...f1, ...f2];
  }

  List<_YoloBox> _ordenarCajas3x3(List<_YoloBox> boxes) {
    boxes.sort((a, b) => a.rect.center.dy.compareTo(b.rect.center.dy));
    List<_YoloBox> f1 = boxes.sublist(0, 3)
      ..sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
    List<_YoloBox> f2 = boxes.sublist(3, 6)
      ..sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
    List<_YoloBox> f3 = boxes.sublist(6, 9)
      ..sort((a, b) => a.rect.center.dx.compareTo(b.rect.center.dx));
    return [...f1, ...f2, ...f3];
  }

  List<_YoloBox> _aplicarNMS(List<_YoloBox> cajas, double umbral) {
    cajas.sort((a, b) => b.score.compareTo(a.score));
    List<_YoloBox> seleccionadas = [];
    for (var caja in cajas) {
      bool superpuesta = false;
      for (var sel in seleccionadas) {
        Rect intersect = caja.rect.intersect(sel.rect);
        if (intersect.width > 0 && intersect.height > 0) {
          double areaI = intersect.width * intersect.height;
          double iou =
              areaI /
              ((caja.rect.width * caja.rect.height) +
                  (sel.rect.width * sel.rect.height) -
                  areaI);
          if (iou > umbral) {
            superpuesta = true;
            break;
          }
        }
      }
      if (!superpuesta) seleccionadas.add(caja);
    }
    return seleccionadas;
  }
}

// 🔴 Añadimos "clase" al modelo de la caja
class _YoloBox {
  final Rect rect;
  final double score;
  final int clase;
  _YoloBox({required this.rect, required this.score, required this.clase});
}
