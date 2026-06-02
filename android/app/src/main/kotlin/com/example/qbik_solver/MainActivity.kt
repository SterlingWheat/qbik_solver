package com.example.qbik_solver

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import com.qbikia.solver.NativeSolver // Importamos nuestro puente JNI

class MainActivity: FlutterActivity() {
    // Este nombre de canal DEBE coincidir exactamente con el que usaremos en Dart
    private val CHANNEL = "com.qbikia.solver/native"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                
                "initSolver" -> {
                    // La inicialización es inmediata (cargar tablas pre-calculadas en C++ si las hubiera)
                    // por lo que es seguro hacerlo aquí.
                    try {
                        val success = NativeSolver.nativeInitSolver()
                        result.success(success)
                    } catch (e: Exception) {
                        result.error("INIT_ERROR", "Error inicializando solver: ${e.message}", null)
                    }
                }
                
                "solveCube" -> {
                    val cubeState = call.argument<String>("cubeState")
                    val maxMoves = call.argument<Int>("maxMoves") ?: 25
                    val timeoutMs = call.argument<Int>("timeoutMs") ?: 5000

                    if (cubeState == null) {
                        result.error("INVALID_ARGUMENT", "El estado del cubo (cubeState) es nulo", null)
                        return@setMethodCallHandler
                    }

                    // 1. Lanzamos el cálculo en un hilo de background (IO) para no congelar la UI
                    CoroutineScope(Dispatchers.IO).launch {
                        try {
                            // Ejecutamos la función pesada en C++
                            val jsonResponse = NativeSolver.nativeSolveCube(cubeState, maxMoves, timeoutMs)
                            
                            // 2. Obligatoriamente volvemos al hilo principal para enviar la respuesta a Flutter
                            withContext(Dispatchers.Main) {
                                result.success(jsonResponse)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                result.error("SOLVER_ERROR", "Fallo al ejecutar solveCube: ${e.message}", null)
                            }
                        }
                    }
                }
                
                else -> {
                    result.notImplemented()
                }
            }
        }
    }
}