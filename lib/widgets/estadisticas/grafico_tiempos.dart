import 'dart:math';
import 'package:flutter/material.dart';

class GraficoTiempos extends StatelessWidget {
  final List<int> tiempos;

  const GraficoTiempos({
    super.key,
    required this.tiempos,
  });

  @override
  Widget build(BuildContext context) {
    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorPrimario = Theme.of(context).colorScheme.primary;

    if (tiempos.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.show_chart_rounded,
              size: 48,
              color: esOscuro ? Colors.white24 : Colors.black26,
            ),
            const SizedBox(height: 16),
            Text(
              'Aún no hay tiempos registrados.\n¡Resuelve un cubo para empezar!',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: esOscuro ? Colors.white54 : Colors.black54,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    if (tiempos.length == 1) {
      return Center(
        child: Text(
          '¡Sigue así! Necesitas al menos 2 tiempos\npara ver tu evolución en el gráfico.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: esOscuro ? Colors.white54 : Colors.black54,
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.only(top: 24, bottom: 8, left: 8, right: 8),
      child: CustomPaint(
        size: Size.infinite,
        painter: _LineChartPainter(
          tiempos: tiempos,
          colorLinea: colorPrimario,
          colorFondo: esOscuro ? Colors.white12 : Colors.black12,
        ),
      ),
    );
  }
}

/// Painter nativo para dibujar la línea de evolución de los tiempos
class _LineChartPainter extends CustomPainter {
  final List<int> tiempos;
  final Color colorLinea;
  final Color colorFondo;

  _LineChartPainter({
    required this.tiempos,
    required this.colorLinea,
    required this.colorFondo,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (tiempos.length < 2) return;

    final maxTiempo = tiempos.reduce(max);
    final minTiempo = tiempos.reduce(min);
    
    // Evitar división por cero si todos los tiempos son exactamente iguales
    final rango = (maxTiempo - minTiempo) == 0 ? 1000 : (maxTiempo - minTiempo);

    final paintLinea = Paint()
      ..color = colorLinea
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final paintPunto = Paint()
      ..color = colorLinea
      ..style = PaintingStyle.fill;

    final path = Path();
    final double stepX = size.width / (tiempos.length - 1);

    List<Offset> puntos = [];

    for (int i = 0; i < tiempos.length; i++) {
      final double x = i * stepX;
      // Invertimos la Y porque en pantallas la Y crece hacia abajo. 
      // Queremos que los tiempos menores (mejores) estén más abajo en la gráfica.
      final double y = size.height - (((tiempos[i] - minTiempo) / rango) * size.height);
      
      puntos.add(Offset(x, y));

      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    // Dibujar la línea de tendencia
    canvas.drawPath(path, paintLinea);

    // Dibujar los puntos (nodos) en cada tiempo
    for (var punto in puntos) {
      canvas.drawCircle(punto, 4.0, paintPunto);
    }

    // Dibujar una suave gradiente debajo de la línea
    final pathGradiente = Path.from(path);
    pathGradiente.lineTo(size.width, size.height);
    pathGradiente.lineTo(0, size.height);
    pathGradiente.close();

    final paintGradiente = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colorLinea.withOpacity(0.3),
          colorLinea.withOpacity(0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));

    canvas.drawPath(pathGradiente, paintGradiente);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) {
    return oldDelegate.tiempos != tiempos ||
           oldDelegate.colorLinea != colorLinea ||
           oldDelegate.colorFondo != colorFondo;
  }
}