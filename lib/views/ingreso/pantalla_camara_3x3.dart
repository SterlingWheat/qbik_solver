import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img;
import '../../servicios/ia/servicio_ia_vision.dart';
import '../../gestores/globales/gestor_configuracion.dart';
import '../../servicios/ia/agrupador_kmeans.dart'; // Si lo creaste, déjalo. Si no, bórralo.

class Camara3x3Controller extends GetxController with WidgetsBindingObserver {
  CameraController? controlador;
  bool camaraInicializada = false;
  List<Color>? coloresDetectados;
  bool _procesandoFotograma = false;

  bool get estaProcesando => _procesandoFotograma;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _inicializarCamara();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    controlador?.dispose();
    super.onClose();
  }

  Future<void> _inicializarCamara() async {
    try {
      final cameras = await availableCameras();
      final cameraTrasera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      controlador = CameraController(
        cameraTrasera,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controlador!.initialize();
      await controlador!.setFlashMode(FlashMode.off);
      await controlador!.setFocusMode(FocusMode.locked);
      camaraInicializada = true;
      update(['camara']);
    } catch (e) {
      debugPrint("Error cámara: $e");
    }
  }

  Future<void> capturarFoto() async {
    if (_procesandoFotograma ||
        controlador == null ||
        !controlador!.value.isInitialized)
      return;

    Get.find<GestorConfiguracion>().ejecutarVibracion();
    _procesandoFotograma = true;
    coloresDetectados = null;
    update(['resultados']);

    try {
      final archivoFoto = await controlador!.takePicture();
      final bytesOriginales = await archivoFoto.readAsBytes();
      img.Image? imagenOriginal = img.decodeImage(bytesOriginales);

      if (imagenOriginal != null) {
        int lado = imagenOriginal.width < imagenOriginal.height
            ? imagenOriginal.width
            : imagenOriginal.height;
        int tamanoRecorte = (lado * 0.7).toInt();
        img.Image imagenRecortada = img.copyCrop(
          imagenOriginal,
          x: (imagenOriginal.width - tamanoRecorte) ~/ 2,
          y: (imagenOriginal.height - tamanoRecorte) ~/ 2,
          width: tamanoRecorte,
          height: tamanoRecorte,
        );

        final bytesListos = img.encodeJpg(imagenRecortada);

        // IA OFFLINE
        final servicioVision = Get.find<ServicioIAVision>();
        List<Color>? colores = await servicioVision.procesarImagen3x3(
          bytesListos,
        );

        if (colores != null && colores.length == 9) {
          coloresDetectados = colores;
        } else {
          _mostrarError();
        }
      }
    } catch (e) {
      _mostrarError();
    } finally {
      _procesandoFotograma = false;
      update(['resultados']);
    }
  }

  // EDICIÓN MANUAL DEL STICKER
  void cambiarColorSticker(int indice) {
    final opciones = [
      Colors.white,
      Colors.yellow,
      Colors.red,
      Colors.orange,
      Colors.blue,
      Colors.green,
    ];
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Get.isDarkMode ? Colors.grey[900] : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              "Corregir Color",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 16,
              runSpacing: 16,
              alignment: WrapAlignment.center,
              children: opciones
                  .map(
                    (color) => GestureDetector(
                      onTap: () {
                        coloresDetectados![indice] = color;
                        update(['resultados']);
                        Get.back();
                      },
                      child: Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.black38, width: 2),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  void _mostrarError() {
    Get.snackbar(
      'Error de lectura',
      'No se encontraron las 9 piezas. Mejora la luz.',
      backgroundColor: Colors.red.shade800,
      colorText: Colors.white,
    );
  }

  void aceptarLectura() {
    Get.back(result: coloresDetectados);
  }

  void cancelarYVolver() {
    Get.back();
  }

  void limpiarLectura() {
    coloresDetectados = null;
    update(['resultados']);
  }
}

class PantallaCamara3x3 extends StatelessWidget {
  final String nombreCara;
  const PantallaCamara3x3({super.key, required this.nombreCara});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.put(Camara3x3Controller());
    return Scaffold(
      backgroundColor: Colors.black,
      body: GetBuilder<Camara3x3Controller>(
        id: 'camara',
        builder: (_) {
          if (!ctrl.camaraInicializada)
            return const Center(child: CircularProgressIndicator());
          final tamano = Get.width * 0.75;
          return Stack(
            children: [
              SizedBox.expand(child: CameraPreview(ctrl.controlador!)),
              CustomPaint(
                size: Size.infinite,
                painter: _OverlayPainter(tamano),
              ),
              Center(
                child: Container(
                  width: tamano,
                  height: tamano,
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.greenAccent, width: 2),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Row(children: [_caja(), _caja(), _caja()]),
                      ),
                      Expanded(
                        child: Row(children: [_caja(), _caja(), _caja()]),
                      ),
                      Expanded(
                        child: Row(children: [_caja(), _caja(), _caja()]),
                      ),
                    ],
                  ),
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Container(
                    margin: const EdgeInsets.only(top: 16),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black54,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "IA Local Offline 3x3",
                      style: TextStyle(
                        color: Colors.greenAccent,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Get.isDarkMode ? Colors.grey[900] : Colors.white,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(32),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "ESCANEANDO: $nombreCara",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      GetBuilder<Camara3x3Controller>(
                        id: 'resultados',
                        builder: (_) {
                          if (ctrl.coloresDetectados != null) {
                            return Column(
                              children: [
                                const Text(
                                  "Toca un color para corregirlo",
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  width: 140,
                                  height: 140,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.black12,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _sticker(0, ctrl),
                                            _sticker(1, ctrl),
                                            _sticker(2, ctrl),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _sticker(3, ctrl),
                                            _sticker(4, ctrl),
                                            _sticker(5, ctrl),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _sticker(6, ctrl),
                                            _sticker(7, ctrl),
                                            _sticker(8, ctrl),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: ctrl.limpiarLectura,
                                        child: const Icon(Icons.refresh),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 2,
                                      child: FilledButton(
                                        onPressed: ctrl.aceptarLectura,
                                        child: const Text("ACEPTAR"),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            );
                          }
                          if (ctrl.estaProcesando)
                            return const CircularProgressIndicator();
                          return SizedBox(
                            width: double.infinity,
                            height: 60,
                            child: FilledButton.icon(
                              onPressed: ctrl.capturarFoto,
                              icon: const Icon(Icons.camera),
                              label: const Text("CAPTURAR"),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _caja() => Expanded(
    child: Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.greenAccent.withOpacity(0.5)),
      ),
    ),
  );

  Widget _sticker(int i, Camara3x3Controller ctrl) {
    return Expanded(
      child: GestureDetector(
        onTap: () => ctrl.cambiarColorSticker(i),
        child: Container(
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(
            color: ctrl.coloresDetectados![i],
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.black45),
          ),
          child: const Center(
            child: Icon(Icons.edit, size: 14, color: Colors.black54),
          ),
        ),
      ),
    );
  }
}

class _OverlayPainter extends CustomPainter {
  final double s;
  _OverlayPainter(this.s);
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width / 2, size.height / 2),
            width: s,
            height: s,
          ),
          const Radius.circular(12),
        ),
      )
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(path, Paint()..color = Colors.black.withOpacity(0.7));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
