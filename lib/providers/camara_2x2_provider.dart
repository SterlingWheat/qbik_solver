import 'dart:typed_data';
import 'package:flutter/foundation.dart'; // Importante para compute()
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;

import '../../gestores/globales/gestor_configuracion.dart';
import '../../servicios/ia/servicio_gemini_vision.dart';
import '../../servicios/ia/servicio_ia_vision.dart';
import 'router_provider.dart';

// --- FUNCIÓN TOP-LEVEL AISLADA (ISOLATE) ---
// Todo el procesamiento pesado se hace en un hilo secundario para no crashear la UI
Uint8List? aislarProcesamientoImagen2x2(Uint8List bytesOriginales) {
  img.Image? imagenOriginal = img.decodeImage(bytesOriginales);
  if (imagenOriginal == null) return null;

  // Corrige la orientación del sensor (Vital para Kociemba)
  imagenOriginal = img.bakeOrientation(imagenOriginal);

  int ladoMenor = imagenOriginal.width < imagenOriginal.height ? imagenOriginal.width : imagenOriginal.height;
  int tamanoRecorte = (ladoMenor * 0.7).toInt();
  int offsetX = (imagenOriginal.width - tamanoRecorte) ~/ 2;
  int offsetY = (imagenOriginal.height - tamanoRecorte) ~/ 2;

  img.Image imagenRecortada = img.copyCrop(imagenOriginal, x: offsetX, y: offsetY, width: tamanoRecorte, height: tamanoRecorte);
  return Uint8List.fromList(img.encodeJpg(imagenRecortada));
}
// -------------------------------------------

class Camara2x2State {
  final CameraController? controlador;
  final bool camaraInicializada;
  final List<Color>? coloresDetectados;
  final List<Color>? coloresOriginales;
  final bool estaProcesando;

  Camara2x2State({
    this.controlador,
    this.camaraInicializada = false,
    this.coloresDetectados,
    this.coloresOriginales,
    this.estaProcesando = false,
  });

  Camara2x2State copyWith({
    CameraController? controlador,
    bool? camaraInicializada,
    List<Color>? coloresDetectados,
    List<Color>? coloresOriginales,
    bool? estaProcesando,
    bool clearColores = false,
  }) {
    return Camara2x2State(
      controlador: controlador ?? this.controlador,
      camaraInicializada: camaraInicializada ?? this.camaraInicializada,
      coloresDetectados: clearColores ? null : (coloresDetectados ?? this.coloresDetectados),
      coloresOriginales: clearColores ? null : (coloresOriginales ?? this.coloresOriginales),
      estaProcesando: estaProcesando ?? this.estaProcesando,
    );
  }
}

class Camara2x2Notifier extends Notifier<Camara2x2State> {
  AppLifecycleListener? _lifecycleListener;

  @override
  Camara2x2State build() {
    _lifecycleListener = AppLifecycleListener(
      onResume: _onResumed,
      onInactive: _onInactive,
      onPause: _onInactive,
    );

    ref.onDispose(() {
      _lifecycleListener?.dispose();
      _cerrarCamaraSegura();
    });

    _inicializarCamara();
    return Camara2x2State();
  }

  void _onResumed() {
    if (!state.camaraInicializada) _inicializarCamara();
  }

  void _onInactive() {
    _cerrarCamaraSegura();
  }

  Future<void> _inicializarCamara() async {
    if (state.controlador != null) return;
    try {
      final cameras = await availableCameras();
      final cameraTrasera = cameras.firstWhere(
        (cam) => cam.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );

      final nuevoControlador = CameraController(
        cameraTrasera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await nuevoControlador.initialize();
      await nuevoControlador.setFlashMode(FlashMode.off);
      await nuevoControlador.setFocusMode(FocusMode.locked);
      await nuevoControlador.setExposureOffset(-0.5);

      state = state.copyWith(
        controlador: nuevoControlador,
        camaraInicializada: true,
      );
    } catch (e) {
      debugPrint("Error al inicializar la cámara: $e");
    }
  }

  Future<void> capturarFoto() async {
    if (state.estaProcesando || state.controlador == null || !state.controlador!.value.isInitialized) return;

    final configState = ref.read(configuracionProvider);
    ref.read(configuracionProvider.notifier).ejecutarVibracion();

    state = state.copyWith(estaProcesando: true, clearColores: true);

    try {
      final archivoFoto = await state.controlador!.takePicture();
      final bytesOriginales = await archivoFoto.readAsBytes();

      // ✨ MAGIA: El trabajo pesado se mueve al hilo secundario. 
      // El hilo principal (UI) queda libre para animar el spinner.
      final Uint8List? bytesListos = await compute(aislarProcesamientoImagen2x2, bytesOriginales);

      if (bytesListos != null) {
        List<Color>? colores;

        if (configState.usarGeminiAPI) {
          final servicioGemini = ref.read(geminiVisionProvider);
          colores = await servicioGemini.procesarFoto2x2(bytesListos);
        } else {
          final servicioIA = ref.read(iaVisionProvider);
          colores = await servicioIA.procesarImagenEstatica(bytesListos, tipoCubo: 2);
        }

        if (colores != null && colores.length == 4) {
          state = state.copyWith(
            coloresDetectados: colores,
            coloresOriginales: List.from(colores),
            estaProcesando: false,
          );
        } else {
          _mostrarError();
        }
      } else {
        _mostrarError();
      }
    } catch (e) {
      _mostrarError();
    }
  }

  void _mostrarError() {
    state = state.copyWith(estaProcesando: false);
    
    final context = rootNavigatorKey.currentContext;
    if (context != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Lectura imprecisa', style: TextStyle(fontWeight: FontWeight.bold)),
              SizedBox(height: 4),
              Text('Acerca más el cubo al recuadro de 2x2, evita reflejos y asegúrate de tener buena luz.'),
            ],
          ),
          backgroundColor: Colors.red.shade800,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      );
    }
  }

  Future<void> _cerrarCamaraSegura() async {
    if (state.controlador != null) {
      try {
        final cam = state.controlador!;
        state = state.copyWith(controlador: null, camaraInicializada: false);
        await cam.dispose();
      } catch (e) {
        debugPrint("Error cerrando cámara: $e");
      }
    }
  }

  void cambiarColorSticker(int index, Color nuevoColor) {
    if (state.coloresDetectados != null) {
      final nuevosColores = List<Color>.from(state.coloresDetectados!);
      nuevosColores[index] = nuevoColor;
      state = state.copyWith(coloresDetectados: nuevosColores);
    }
  }

  Future<List<Color>?> aceptarLectura() async {
    final configState = ref.read(configuracionProvider);
    ref.read(configuracionProvider.notifier).ejecutarVibracion();

    if (state.coloresDetectados != null) {
      state = state.copyWith(estaProcesando: true);

      if (!configState.usarGeminiAPI && state.coloresOriginales != null) {
        ref.read(iaVisionProvider).registrarCorrecciones(state.coloresOriginales!, state.coloresDetectados!);
      }

      final resultadosFinales = state.coloresDetectados;
      await _cerrarCamaraSegura();
      await Future.delayed(const Duration(milliseconds: 150));
      return resultadosFinales;
    }
    return null;
  }

  void limpiarLectura() {
    ref.read(configuracionProvider.notifier).ejecutarVibracion();
    state = state.copyWith(clearColores: true);
  }
}

final camara2x2Provider = NotifierProvider.autoDispose<Camara2x2Notifier, Camara2x2State>(Camara2x2Notifier.new);