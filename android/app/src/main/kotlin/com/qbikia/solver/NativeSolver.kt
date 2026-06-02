package com.qbikia.solver

object NativeSolver {

    // Carga la librería nativa al iniciar el object
    init { 
        System.loadLibrary("qbik_solver") 
    }

    // Declaraciones de las funciones C++ (implementadas en solver_api.cpp)
    external fun nativeInitSolver(): Boolean
    
    external fun nativeSolveCube(
        cubeState: String,
        maxMoves: Int = 25,
        timeoutMs: Int = 5000
    ): String  // Devuelve el JSON crudo directamente
}
