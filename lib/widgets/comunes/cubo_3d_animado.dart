import 'package:flutter/material.dart';
import 'dart:math';

class Cubo3DAnimado extends StatefulWidget {
  final int dimension;
  final List<Color> estadoColores;

  const Cubo3DAnimado({
    super.key,
    required this.dimension,
    required this.estadoColores,
  });

  @override
  State<Cubo3DAnimado> createState() => _Cubo3DAnimadoState();
}

class _Cubo3DAnimadoState extends State<Cubo3DAnimado> {
  double rx = -pi / 6;
  double ry = pi / 4;

  @override
  Widget build(BuildContext context) {
    double tamano = widget.dimension == 3 ? 120.0 : 90.0;

    return GestureDetector(
      onPanUpdate: (detalles) {
        setState(() {
          ry -= detalles.delta.dx * 0.01;
          rx += detalles.delta.dy * 0.01;
        });
      },
      child: Container(
        color: Colors.transparent, // Captura los toques
        alignment: Alignment.center,
        child: SizedBox(
          width: tamano,
          height: tamano,
          // Ya no hay Transform global aquí. El Stack recibe las caras ya transformadas
          child: Stack(
            clipBehavior: Clip.none,
            children: _ordenarCarasPorProfundidad(tamano),
          ),
        ),
      ),
    );
  }

  List<Widget> _ordenarCarasPorProfundidad(double t) {
    int p = widget.dimension * widget.dimension;

    // Solución: Usar Matrix4.translationValues(x, y, z) en lugar de translate
    var caras = [
      _Cara(
        0,
        Matrix4.translationValues(0.0, -t / 2, 0.0)..rotateX(-pi / 2),
        _crearCaraGrid(0, t),
      ),
      _Cara(
        1,
        Matrix4.translationValues(t / 2, 0.0, 0.0)..rotateY(pi / 2),
        _crearCaraGrid(p, t),
      ),
      _Cara(
        2,
        Matrix4.translationValues(0.0, 0.0, t / 2),
        _crearCaraGrid(p * 2, t),
      ),
      _Cara(
        3,
        Matrix4.translationValues(0.0, t / 2, 0.0)..rotateX(pi / 2),
        _crearCaraGrid(p * 3, t),
      ),
      _Cara(
        4,
        Matrix4.translationValues(-t / 2, 0.0, 0.0)..rotateY(-pi / 2),
        _crearCaraGrid(p * 4, t),
      ),
      _Cara(
        5,
        Matrix4.translationValues(0.0, 0.0, -t / 2)..rotateY(pi),
        _crearCaraGrid(p * 5, t),
      ),
    ];

    // Matriz de rotación y perspectiva global
    Matrix4 rotacionGlobal = Matrix4.identity()
      ..setEntry(3, 2, 0.001) // Perspectiva real
      ..rotateX(rx)
      ..rotateY(ry);

    for (var c in caras) {
      // Multiplicamos la global por la local antes de renderizar
      c.matrizFinal = rotacionGlobal.multiplied(c.matLocal);

      // Proyectamos el centro de la cara para saber qué tan lejos está (Z-Sorting)
      var vectorPosicion = rotacionGlobal.transform3(
        c.matLocal.getTranslation(),
      );
      c.z = vectorPosicion.z;
    }

    // Ordenamos de atrás hacia adelante
    caras.sort((a, b) => a.z.compareTo(b.z));

    return caras
        .map(
          (c) => Transform(
            alignment: Alignment.center,
            transform: c.matrizFinal!, // Aplicamos la matriz unificada
            child: c.widgetBase,
          ),
        )
        .toList();
  }

  Widget _crearCaraGrid(int indiceBase, double t) {
    int piezas = widget.dimension * widget.dimension;
    return Container(
      width: t,
      height: t,
      decoration: BoxDecoration(
        color: Colors.black,
        border: Border.all(color: Colors.black, width: 2),
      ),
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: widget.dimension,
          crossAxisSpacing: 2,
          mainAxisSpacing: 2,
        ),
        itemCount: piezas,
        itemBuilder: (ctx, i) {
          Color c = (widget.estadoColores.length > indiceBase + i)
              ? widget.estadoColores[indiceBase + i]
              : Colors.grey.shade800;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            decoration: BoxDecoration(
              color: c,
              borderRadius: BorderRadius.circular(4),
            ),
          );
        },
      ),
    );
  }
}

class _Cara {
  final int id;
  final Matrix4 matLocal;
  final Widget widgetBase;
  double z = 0;
  Matrix4? matrizFinal;
  _Cara(this.id, this.matLocal, this.widgetBase);
}
