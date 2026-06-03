import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:get/get.dart';
import 'package:image/image.dart' as img; 
import '../../servicios/ia/servicio_gemini_vision.dart';
import '../../servicios/ia/servicio_ia_vision.dart'; 
import '../../gestores/globales/gestor_configuracion.dart';

class Camara3x3Controller extends GetxController with WidgetsBindingObserver {
  CameraController? controlador;
  bool camaraInicializada = false;
  List<Color>? coloresDetectados; 
  List<Color>? coloresOriginales; 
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
    _cerrarCamaraSegura();
    super.onClose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _cerrarCamaraSegura();
    } else if (state == AppLifecycleState.resumed) {
      if (!camaraInicializada) _inicializarCamara();
    }
  }

  Future<void> _inicializarCamara() async {
    if (controlador != null) return; 
    try {
      final cameras = await availableCameras();
      final cameraTrasera = cameras.firstWhere((cam) => cam.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);

      CameraController nuevoControlador = CameraController(cameraTrasera, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);

      await nuevoControlador.initialize();
      await nuevoControlador.setFlashMode(FlashMode.off);
      await nuevoControlador.setFocusMode(FocusMode.locked);
      await nuevoControlador.setExposureOffset(-0.5); 

      controlador = nuevoControlador;
      camaraInicializada = true;
      update(['camara']);
    } catch (e) {}
  }

  Future<void> capturarFoto() async {
    if (_procesandoFotograma || controlador == null || !controlador!.value.isInitialized) return;
    
    final config = Get.find<GestorConfiguracion>();
    config.ejecutarVibracion();
    
    _procesandoFotograma = true;
    coloresDetectados = null;
    coloresOriginales = null;
    update(['resultados']);

    try {
      final XFile archivoFoto = await controlador!.takePicture();
      final bytesOriginales = await archivoFoto.readAsBytes();

      img.Image? imagenOriginal = img.decodeImage(bytesOriginales);
      
      if (imagenOriginal != null) {
        int ladoMenor = imagenOriginal.width < imagenOriginal.height ? imagenOriginal.width : imagenOriginal.height;
        int tamanoRecorte = (ladoMenor * 0.7).toInt(); 
        int offsetX = (imagenOriginal.width - tamanoRecorte) ~/ 2;
        int offsetY = (imagenOriginal.height - tamanoRecorte) ~/ 2;

        img.Image imagenRecortada = img.copyCrop(imagenOriginal, x: offsetX, y: offsetY, width: tamanoRecorte, height: tamanoRecorte);
        final bytesListos = img.encodeJpg(imagenRecortada);
        List<Color>? colores;

        if (config.usarGeminiAPI.value) {
          final servicioGemini = Get.find<ServicioGeminiVision>();
          colores = await servicioGemini.procesarFoto3x3(bytesListos);
        } else {
          final servicioIA = Get.find<ServicioIAVision>();
          colores = await servicioIA.procesarImagenEstatica(bytesListos, tipoCubo: 3);
        }

        if (colores != null && colores.length == 9) {
          coloresDetectados = colores;
          coloresOriginales = List.from(colores);
        } else {
          _mostrarError();
        }
      } else {
         _mostrarError();
      }
    } catch (e) {
      _mostrarError();
    } finally {
      _procesandoFotograma = false;
      update(['resultados']);
    }
  }

  void _mostrarError() {
     Get.snackbar('Lectura imprecisa', 'Acerca más el cubo al recuadro de 3x3, evita reflejos y asegúrate de tener buena luz.', backgroundColor: Colors.red.shade800, colorText: Colors.white, snackPosition: SnackPosition.TOP);
  }

  Future<void> _cerrarCamaraSegura() async {
    if (controlador != null) {
      try {
        final CameraController cam = controlador!;
        controlador = null;
        camaraInicializada = false;
        update(['camara']); 
        await cam.dispose(); 
      } catch (e) {}
    }
  }

  // 🔥 SOLUCIÓN: Eliminado el candado `if (index == 4)` que impedía editar el centro.
  void cambiarColorSticker(int index, Color nuevoColor) {
    if (coloresDetectados != null) {
      coloresDetectados![index] = nuevoColor;
      update(['resultados']);
    }
  }

  Future<void> aceptarLectura() async {
    final config = Get.find<GestorConfiguracion>();
    config.ejecutarVibracion();
    
    if (coloresDetectados != null) {
      _procesandoFotograma = true; 
      update(['resultados']);
      
      if (!config.usarGeminiAPI.value && coloresOriginales != null) {
        Get.find<ServicioIAVision>().registrarCorrecciones(coloresOriginales!, coloresDetectados!);
      }

      final resultadosFinales = coloresDetectados; 
      await _cerrarCamaraSegura(); 
      await Future.delayed(const Duration(milliseconds: 150));
      Get.back(result: resultadosFinales); 
    }
  }

  Future<void> cancelarYVolver() async {
    Get.find<GestorConfiguracion>().ejecutarVibracion();
    _procesandoFotograma = true;
    update(['resultados']);
    await _cerrarCamaraSegura(); 
    Get.back(); 
  }

  Future<void> limpiarLectura() async {
    Get.find<GestorConfiguracion>().ejecutarVibracion();
    coloresDetectados = null;
    coloresOriginales = null;
    update(['resultados']);
  }
}

// ═══════════════════════════════════════════════════════════════

class PantallaCamara3x3 extends StatelessWidget {
  final String nombreCara;

  const PantallaCamara3x3({super.key, required this.nombreCara});

  @override
  Widget build(BuildContext context) {
    final ctrl = Get.put(Camara3x3Controller());
    final config = Get.find<GestorConfiguracion>(); 
    final esOscuro = Get.isDarkMode;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GetBuilder<Camara3x3Controller>(
        id: 'camara',
        builder: (_) {
          if (!ctrl.camaraInicializada || ctrl.controlador == null) {
            return const Center(child: CircularProgressIndicator(color: Colors.blueAccent));
          }

          final anchoPantalla = Get.width;
          final tamanoEncuadre = anchoPantalla * 0.75; 

          return Stack(
            children: [
              SizedBox(width: double.infinity, height: double.infinity, child: CameraPreview(ctrl.controlador!)),
              CustomPaint(size: Size.infinite, painter: _PintorOverlayEscaner3x3(tamanoEncuadre)),
              Center(
                child: Container(
                  width: tamanoEncuadre, height: tamanoEncuadre,
                  decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent, width: 2)),
                  child: Column(children: [
                    Expanded(child: _construirFilaEncuadre()),
                    Expanded(child: _construirFilaEncuadre()),
                    Expanded(child: _construirFilaEncuadre()),
                  ]),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Obx(() {
                      bool usaGemini = config.usarGeminiAPI.value;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(usaGemini ? Icons.cloud_sync_rounded : Icons.memory, color: usaGemini ? Colors.blueAccent : Colors.greenAccent, size: 16),
                            const SizedBox(width: 8),
                            Text(usaGemini ? "Motor Gemini 3x3 (Nube)" : "Híbrido 3x3 Offline + KNN", style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: CircleAvatar(backgroundColor: Colors.black54, child: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: Colors.white), onPressed: ctrl.cancelarYVolver)),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                  decoration: BoxDecoration(color: esOscuro ? Colors.grey[900] : Colors.white, borderRadius: const BorderRadius.vertical(top: Radius.circular(32)), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20)]),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text("ESCANEANDO CARA", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 1.5)),
                      const SizedBox(height: 4),
                      Text(nombreCara, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.blueAccent)),
                      const SizedBox(height: 24),
                      GetBuilder<Camara3x3Controller>(
                        id: 'resultados',
                        builder: (_) {
                          if (ctrl.coloresDetectados != null && ctrl.coloresDetectados!.length == 9) {
                            return Column(
                              children: [
                                Text("Toca un color para corregirlo", style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                                const SizedBox(height: 8),
                                Container(
                                  width: 120, height: 120,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(color: esOscuro ? Colors.black26 : Colors.grey[200], borderRadius: BorderRadius.circular(12)),
                                  child: Column(
                                    children: [
                                      Expanded(child: Row(children: [
                                        _construirMiniSticker(0, ctrl.coloresDetectados![0], ctrl),
                                        _construirMiniSticker(1, ctrl.coloresDetectados![1], ctrl),
                                        _construirMiniSticker(2, ctrl.coloresDetectados![2], ctrl),
                                      ])),
                                      Expanded(child: Row(children: [
                                        _construirMiniSticker(3, ctrl.coloresDetectados![3], ctrl),
                                        _construirMiniSticker(4, ctrl.coloresDetectados![4], ctrl),
                                        _construirMiniSticker(5, ctrl.coloresDetectados![5], ctrl),
                                      ])),
                                      Expanded(child: Row(children: [
                                        _construirMiniSticker(6, ctrl.coloresDetectados![6], ctrl),
                                        _construirMiniSticker(7, ctrl.coloresDetectados![7], ctrl),
                                        _construirMiniSticker(8, ctrl.coloresDetectados![8], ctrl),
                                      ])),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(flex: 1, child: OutlinedButton(onPressed: ctrl.limpiarLectura, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: const Icon(Icons.refresh_rounded))),
                                    const SizedBox(width: 12),
                                    Expanded(flex: 3, child: FilledButton.icon(onPressed: ctrl.aceptarLectura, icon: const Icon(Icons.check_circle_rounded), label: const Text("ACEPTAR"), style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 14), backgroundColor: Colors.green.shade600, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))))),
                                  ],
                                )
                              ],
                            );
                          } else if (ctrl.estaProcesando) {
                            return const CircularProgressIndicator();
                          } else {
                            return SizedBox(width: double.infinity, height: 60, child: FilledButton.icon(onPressed: ctrl.capturarFoto, icon: const Icon(Icons.camera_alt_rounded), label: const Text("CAPTURAR FOTO"), style: FilledButton.styleFrom(backgroundColor: Colors.blueAccent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)))));
                          }
                        }
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }
      ),
    );
  }

  Widget _construirFilaEncuadre() {
    return Row(children: [
      Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
      Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
      Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
    ]);
  }

  Widget _construirMiniSticker(int index, Color color, Camara3x3Controller ctrl) {
    return Expanded(
      child: GestureDetector(
        onTap: () => _mostrarPaletaCorreccion(index, ctrl),
        child: Container(
          margin: const EdgeInsets.all(1.5),
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3), border: Border.all(color: Colors.black26, width: 1)),
        ),
      ),
    );
  }

  void _mostrarPaletaCorreccion(int index, Camara3x3Controller ctrl) {
    Get.bottomSheet(
      Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(color: Get.theme.scaffoldBackgroundColor, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("Corregir Color", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 20, runSpacing: 20, alignment: WrapAlignment.center,
              children: [Colors.white, Colors.red, Colors.green, Colors.yellow, Colors.orange, Colors.blue].map((c) => GestureDetector(
                onTap: () {
                  ctrl.cambiarColorSticker(index, c);
                  Get.back();
                },
                child: Container(width: 56, height: 56, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: Colors.black38, width: 2), boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(2, 2))])),
              )).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _PintorOverlayEscaner3x3 extends CustomPainter {
  final double tamanoEncuadre;
  _PintorOverlayEscaner3x3(this.tamanoEncuadre);

  @override
  void paint(Canvas canvas, Size size) {
    final backgroundPaint = Paint()..color = Colors.black.withOpacity(0.65);
    final outerRect = Rect.fromLTWH(0, 0, size.width, size.height);
    final innerRect = Rect.fromCenter(center: Offset(size.width / 2, size.height / 2), width: tamanoEncuadre, height: tamanoEncuadre);
    final path = Path()..fillType = PathFillType.evenOdd..addRect(outerRect)..addRRect(RRect.fromRectAndRadius(innerRect, const Radius.circular(12)));
    canvas.drawPath(path, backgroundPaint);
  }
  @override bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}