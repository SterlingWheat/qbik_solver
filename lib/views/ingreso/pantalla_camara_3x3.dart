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
      if (!camaraInicializada) {
        _inicializarCamara();
      }
    }
  }

  Future<void> _inicializarCamara() async {
    if (controlador != null) return; // Evitar dobles inicializaciones
    try {
      final cameras = await availableCameras();
      final cameraTrasera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      // Usar ImageFormatGroup.jpeg mejora la estabilidad en Android
      CameraController nuevoControlador = CameraController(
        cameraTrasera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg, 
      );

      await nuevoControlador.initialize();
      
      await nuevoControlador.setFlashMode(FlashMode.off);
      await nuevoControlador.setFocusMode(FocusMode.locked);
      await nuevoControlador.setExposureOffset(-0.5); 

      controlador = nuevoControlador;
      camaraInicializada = true;
      update(['camara']);
    } catch (e) {
      debugPrint("Error al inicializar la cámara: $e");
    }
  }

  // FLUJO DE CAPTURA HÍBRIDO (GEMINI O IA LOCAL)
  Future<void> capturarFoto() async {
    if (_procesandoFotograma || controlador == null || !controlador!.value.isInitialized) return;
    
    final config = Get.find<GestorConfiguracion>();
    config.ejecutarVibracion();
    
    _procesandoFotograma = true;
    coloresDetectados = null;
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

        img.Image imagenRecortada = img.copyCrop(
          imagenOriginal, 
          x: offsetX, 
          y: offsetY, 
          width: tamanoRecorte, 
          height: tamanoRecorte
        );

        final bytesListos = img.encodeJpg(imagenRecortada);
        List<Color>? colores;

        if (config.usarGeminiAPI.value) {
          debugPrint("📡 Enviando foto a Gemini (Nube)...");
          final servicioGemini = Get.find<ServicioGeminiVision>();
          colores = await servicioGemini.procesarFoto3x3(bytesListos);
        } else {
          debugPrint("🧠 Procesando foto con IA Local (Offline)...");
          final servicioIA = Get.find<ServicioIAVision>();
          colores = await servicioIA.procesarImagenEstatica(bytesListos, tipoCubo: 3);
        }

        if (colores != null && colores.length == 9) {
          coloresDetectados = colores;
        } else {
          _mostrarError();
        }
      } else {
         _mostrarError();
      }
    } catch (e) {
      debugPrint("Error en captura: $e");
      _mostrarError();
    } finally {
      _procesandoFotograma = false;
      update(['resultados']);
    }
  }

  void _mostrarError() {
     Get.snackbar(
        'Lectura imprecisa',
        'Acerca más el cubo al recuadro de 3x3, evita reflejos y asegúrate de tener buena luz.',
        backgroundColor: Colors.red.shade800,
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
      );
  }

  // 🔥 FIX CRÍTICO DEL CRASH (Cierre seguro de hardware)
  Future<void> _cerrarCamaraSegura() async {
    if (controlador != null) {
      try {
        final CameraController cam = controlador!;
        controlador = null; // 1. Anulamos referencia para evitar operaciones fantasma
        camaraInicializada = false;
        update(['camara']); // 2. Quitamos el widget de la UI
        await cam.dispose(); // 3. Apagamos el hardware en segundo plano de forma segura
      } catch (e) {
        debugPrint("Cierre de cámara interceptado: $e");
      }
    }
  }

  // 🔥 ESPERAR A QUE LA CÁMARA SE CIERRE ANTES DE SALIR
  Future<void> aceptarLectura() async {
    Get.find<GestorConfiguracion>().ejecutarVibracion();
    if (coloresDetectados != null && coloresDetectados!.length == 9) {
      _procesandoFotograma = true; 
      update(['resultados']);
      
      final resultadosFinales = coloresDetectados; // Guardar variable
      await _cerrarCamaraSegura(); // Cierra el hardware
      Get.back(result: resultadosFinales); // Sale de la pantalla
    }
  }

  // 🔥 ESPERAR A QUE LA CÁMARA SE CIERRE ANTES DE SALIR
  Future<void> cancelarYVolver() async {
    Get.find<GestorConfiguracion>().ejecutarVibracion();
    _procesandoFotograma = true;
    update(['resultados']);
    
    await _cerrarCamaraSegura(); // Cierra el hardware
    Get.back(); // Sale de la pantalla
  }

  Future<void> limpiarLectura() async {
    Get.find<GestorConfiguracion>().ejecutarVibracion();
    coloresDetectados = null;
    update(['resultados']);
  }
}

// ═══════════════════════════════════════════════════════════════
// VISTA INTERFAZ GRÁFICA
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
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.blueAccent),
                  SizedBox(height: 16),
                  Text("Iniciando Cámara...", style: TextStyle(color: Colors.white70)),
                ],
              ),
            );
          }

          final anchoPantalla = Get.width;
          final tamanoEncuadre = anchoPantalla * 0.75; 

          return Stack(
            children: [
              SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: CameraPreview(ctrl.controlador!),
              ),
              CustomPaint(
                size: Size.infinite,
                painter: _PintorOverlayEscaner3x3(tamanoEncuadre),
              ),
              // ENCUADRE VERDE 3x3
              Center(
                child: Container(
                  width: tamanoEncuadre,
                  height: tamanoEncuadre,
                  decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent, width: 2)),
                  child: Column(
                    children: [
                      Expanded(child: _construirFilaEncuadre()),
                      Expanded(child: _construirFilaEncuadre()),
                      Expanded(child: _construirFilaEncuadre()),
                    ],
                  ),
                ),
              ),
              // INDICADOR DINÁMICO DEL MOTOR DE IA
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Obx(() {
                      bool usaGemini = config.usarGeminiAPI.value;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.black54,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              usaGemini ? Icons.cloud_sync_rounded : Icons.memory, 
                              color: usaGemini ? Colors.blueAccent : Colors.greenAccent, 
                              size: 16
                            ),
                            const SizedBox(width: 8),
                            Text(
                              usaGemini ? "Motor Gemini 3x3 (Nube)" : "Motor IA Local 3x3 (Offline)",
                              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }),
                  ),
                ),
              ),
              // BOTÓN VOLVER
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: CircleAvatar(
                    backgroundColor: Colors.black54,
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                      onPressed: ctrl.cancelarYVolver,
                    ),
                  ),
                ),
              ),
              // PANEL INFERIOR
              Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
                  decoration: BoxDecoration(
                    color: esOscuro ? Colors.grey[900] : Colors.white,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20)],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        "ESCANEANDO CARA",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 1.5),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        nombreCara,
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: Colors.blueAccent),
                      ),
                      const SizedBox(height: 24),
                      GetBuilder<Camara3x3Controller>(
                        id: 'resultados',
                        builder: (_) {
                          if (ctrl.coloresDetectados != null && ctrl.coloresDetectados!.length == 9) {
                            return Column(
                              children: [
                                // RESULTADO MINIATURA 3x3
                                Container(
                                  width: 120, height: 120,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: esOscuro ? Colors.black26 : Colors.grey[200],
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    children: [
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _construirMiniSticker(ctrl.coloresDetectados![0]),
                                            _construirMiniSticker(ctrl.coloresDetectados![1]),
                                            _construirMiniSticker(ctrl.coloresDetectados![2]),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _construirMiniSticker(ctrl.coloresDetectados![3]),
                                            _construirMiniSticker(ctrl.coloresDetectados![4]),
                                            _construirMiniSticker(ctrl.coloresDetectados![5]),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            _construirMiniSticker(ctrl.coloresDetectados![6]),
                                            _construirMiniSticker(ctrl.coloresDetectados![7]),
                                            _construirMiniSticker(ctrl.coloresDetectados![8]),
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
                                      flex: 1,
                                      child: OutlinedButton(
                                        onPressed: ctrl.limpiarLectura,
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(vertical: 14),
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                        ),
                                        child: const Icon(Icons.refresh_rounded),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      flex: 3,
                                      child: FilledButton.icon(
                                        onPressed: ctrl.aceptarLectura,
                                        icon: const Icon(Icons.check_circle_rounded),
                                        label: const Text("ACEPTAR", style: TextStyle(fontWeight: FontWeight.bold)),
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(vertical: 14),
                                          backgroundColor: Colors.green.shade600,
                                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                        ),
                                      ),
                                    ),
                                  ],
                                )
                              ],
                            );
                          } else if (ctrl.estaProcesando) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 30),
                              child: Column(
                                children: [
                                  const CircularProgressIndicator(strokeWidth: 3),
                                  const SizedBox(height: 16),
                                  Obx(() => Text(
                                    config.usarGeminiAPI.value 
                                      ? "Gemini analizando cuadrícula 3x3..." 
                                      : "IA analizando cuadrícula 3x3...", 
                                    style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w600)
                                  )),
                                ],
                              ),
                            );
                          } else {
                            // BOTÓN DE CAPTURA
                            return SizedBox(
                              width: double.infinity,
                              height: 60,
                              child: FilledButton.icon(
                                onPressed: ctrl.capturarFoto,
                                icon: const Icon(Icons.camera_alt_rounded, size: 28),
                                label: const Text("CAPTURAR FOTO", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.blueAccent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                ),
                              ),
                            );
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
    return Row(
      children: [
        Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
        Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
        Expanded(child: Container(decoration: BoxDecoration(border: Border.all(color: Colors.greenAccent.withOpacity(0.5))))),
      ],
    );
  }

  Widget _construirMiniSticker(Color color) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: Colors.black26, width: 1),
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
    final innerRect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: tamanoEncuadre,
      height: tamanoEncuadre,
    );

    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(outerRect)
      ..addRRect(RRect.fromRectAndRadius(innerRect, const Radius.circular(12)));

    canvas.drawPath(path, backgroundPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}