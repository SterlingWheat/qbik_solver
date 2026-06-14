import 'dart:typed_data';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';

// Rutas relativas corregidas (suben solo 1 nivel desde /providers/)
import '../gestores/globales/gestor_configuracion.dart';
import '../servicios/ia/servicio_gemini_vision.dart';
import '../servicios/ia/servicio_ia_vision.dart';
import 'router_provider.dart';

// --- FUNCIONES AISLADAS ---
Uint8List? aislarProcesamientoImagen2x2(Uint8List bytesOriginales) {
  img.Image? imagenOriginal = img.decodeImage(bytesOriginales);
  if (imagenOriginal == null) return null;
  imagenOriginal = img.bakeOrientation(imagenOriginal);
  int ladoMenor = imagenOriginal.width < imagenOriginal.height ? imagenOriginal.width : imagenOriginal.height;
  int tamanoRecorte = (ladoMenor * 0.7).toInt();
  int offsetX = (imagenOriginal.width - tamanoRecorte) ~/ 2;
  int offsetY = (imagenOriginal.height - tamanoRecorte) ~/ 2;
  img.Image imagenRecortada = img.copyCrop(imagenOriginal, x: offsetX, y: offsetY, width: tamanoRecorte, height: tamanoRecorte);
  return Uint8List.fromList(img.encodeJpg(imagenRecortada));
}

// MUTEX GLOBAL
Future<void>? _tareaCierreCamara2x2;

class Camara2x2State {
  final CameraController? controlador;
  final bool camaraInicializada;
  final List<Color>? coloresDetectados;
  final List<Color>? coloresOriginales;
  final bool estaProcesando;
  final String? errorPermiso;

  Camara2x2State({
    this.controlador,
    this.camaraInicializada = false,
    this.coloresDetectados,
    this.coloresOriginales,
    this.estaProcesando = false,
    this.errorPermiso,
  });

  Camara2x2State copyWith({
    CameraController? controlador,
    bool? camaraInicializada,
    List<Color>? coloresDetectados,
    List<Color>? coloresOriginales,
    bool? estaProcesando,
    bool clearColores = false,
    String? errorPermiso,
    bool clearErrorPermiso = false,
  }) {
    return Camara2x2State(
      controlador: controlador ?? this.controlador,
      camaraInicializada: camaraInicializada ?? this.camaraInicializada,
      coloresDetectados: clearColores ? null : (coloresDetectados ?? this.coloresDetectados),
      coloresOriginales: clearColores ? null : (coloresOriginales ?? this.coloresOriginales),
      estaProcesando: estaProcesando ?? this.estaProcesando,
      errorPermiso: clearErrorPermiso ? null : (errorPermiso ?? this.errorPermiso),
    );
  }
}

class Camara2x2Notifier extends Notifier<Camara2x2State> {
  AppLifecycleListener? _lifecycleListener;
  bool _estaInicializando = false;
  bool _isDisposed = false;

  @override
  Camara2x2State build() {
    _isDisposed = false;
    _lifecycleListener = AppLifecycleListener(
      onResume: _onResumed,
      onInactive: _onInactive,
      onPause: _onInactive,
    );

    ref.onDispose(() {
      _isDisposed = true;
      _lifecycleListener?.dispose();
      _cerrarCamaraSegura();
    });

    Future.microtask(() => _inicializarCamara());
    return Camara2x2State();
  }

  void _onResumed() {
    if (!state.camaraInicializada && !_estaInicializando && !_isDisposed) _inicializarCamara();
  }

  void _onInactive() {
    if (!_estaInicializando && !_isDisposed) _cerrarCamaraSegura();
  }

  Future<void> _inicializarCamara() async {
    if (_estaInicializando || state.controlador != null || _isDisposed) return;
    _estaInicializando = true;

    try {
      if (_tareaCierreCamara2x2 != null) {
        await _tareaCierreCamara2x2;
      }

      if (_isDisposed) return;

      final status = await Permission.camera.request();
      if (!status.isGranted) {
        if (!_isDisposed) state = state.copyWith(errorPermiso: "Permiso de cámara denegado.");
        return;
      }
      
      if (!_isDisposed) state = state.copyWith(clearErrorPermiso: true);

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

      if (!_isDisposed) {
        state = state.copyWith(controlador: nuevoControlador, camaraInicializada: true);
      } else {
        await nuevoControlador.dispose();
      }
    } catch (e) {
      debugPrint("Error al inicializar la cámara: $e");
      if (!_isDisposed) state = state.copyWith(errorPermiso: "Error de hardware al abrir la cámara.");
    } finally {
      _estaInicializando = false;
    }
  }

  Future<void> capturarFoto() async {
    if (_isDisposed || state.estaProcesando || state.controlador == null || !state.controlador!.value.isInitialized) return;

    final configState = ref.read(configuracionProvider);
    ref.read(configuracionProvider.notifier).ejecutarVibracion();
    state = state.copyWith(estaProcesando: true, clearColores: true);

    try {
      final archivoFoto = await state.controlador!.takePicture();
      final bytesOriginales = await archivoFoto.readAsBytes();
      
      if (_isDisposed) return; 

      final Uint8List? bytesListos = await compute(aislarProcesamientoImagen2x2, bytesOriginales);

      if (_isDisposed) return;

      if (bytesListos != null) {
        List<Color>? colores;
        if (configState.usarGeminiAPI) {
          final servicioGemini = ref.read(geminiVisionProvider);
          colores = await servicioGemini.procesarFoto2x2(bytesListos);
        } else {
          final servicioIA = ref.read(iaVisionProvider);
          colores = await servicioIA.procesarImagenEstatica(bytesListos, tipoCubo: 2);
        }

        if (_isDisposed) return; 

        if (colores != null && colores.length == 4) {
          state = state.copyWith(coloresDetectados: colores, coloresOriginales: List.from(colores), estaProcesando: false);
        } else {
          _mostrarError();
        }
      } else {
        _mostrarError();
      }
    } catch (e) {
      if (!_isDisposed) _mostrarError();
    }
  }

  void _mostrarError() {
    if (_isDisposed) return;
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

  void _cerrarCamaraSegura() {
    if (state.controlador != null) {
      final cam = state.controlador!;
      try {
        state = state.copyWith(controlador: null, camaraInicializada: false);
      } catch (_) {}

      _tareaCierreCamara2x2 = () async {
        await Future.delayed(const Duration(milliseconds: 250));
        try {
          await cam.dispose();
        } catch (e) {
          debugPrint("Error nativo cerrando cámara 2x2: $e");
        }
      }();
    }
  }

  void cambiarColorSticker(int index, Color nuevoColor) {
    if (state.coloresDetectados != null && !_isDisposed) {
      final nuevosColores = List<Color>.from(state.coloresDetectados!);
      nuevosColores[index] = nuevoColor;
      state = state.copyWith(coloresDetectados: nuevosColores);
    }
  }

  Future<List<Color>?> aceptarLectura() async {
    if (_isDisposed) return null;
    
    final configState = ref.read(configuracionProvider);
    ref.read(configuracionProvider.notifier).ejecutarVibracion();

    if (state.coloresDetectados != null) {
      state = state.copyWith(estaProcesando: true);

      if (!configState.usarGeminiAPI && state.coloresOriginales != null) {
        ref.read(iaVisionProvider).registrarCorrecciones(state.coloresOriginales!, state.coloresDetectados!);
      }

      final resultadosFinales = state.coloresDetectados;
      await Future.delayed(const Duration(milliseconds: 150));
      return resultadosFinales;
    }
    return null;
  }

  void limpiarLectura() {
    if (_isDisposed) return;
    ref.read(configuracionProvider.notifier).ejecutarVibracion();
    state = state.copyWith(clearColores: true);
  }
}

// ESTA LÍNEA ES VITAL PARA QUE PANTALLA_CAMARA_2X2 NO ARROJE ERRORES
final camara2x2Provider = NotifierProvider.autoDispose<Camara2x2Notifier, Camara2x2State>(Camara2x2Notifier.new);