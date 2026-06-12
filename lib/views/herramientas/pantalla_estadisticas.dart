import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/estadisticas_ui_provider.dart';
import '../../gestores/globales/gestor_estadisticas.dart';
import '../../widgets/comunes/fondo_decorativo.dart';
import '../../widgets/estadisticas/tarjeta_kpi.dart';
import '../../widgets/estadisticas/grafico_tiempos.dart';

class PantallaEstadisticas extends ConsumerWidget {
  const PantallaEstadisticas({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 1. Escuchamos qué disciplina se está visualizando (Ej: "Cubo 3x3")
    final disciplinaFiltro = ref.watch(estadisticasUiProvider);
    final uiNotifier = ref.read(estadisticasUiProvider.notifier);

    // 2. Escuchamos la base de datos de tiempos en caso de que se agregue uno nuevo
    ref.watch(estadisticasProvider); 
    final gestorEstadisticas = ref.read(estadisticasProvider.notifier);

    final esOscuro = Theme.of(context).brightness == Brightness.dark;
    final colorTexto = esOscuro ? Colors.white : Colors.black87;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        title: const Text('Tus Estadísticas'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: colorTexto),
          onPressed: () => context.pop(),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: FondoDecorativo(
        child: SafeArea(
          child: Column(
            children: [
              // Selector de Disciplina
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: esOscuro ? Colors.white.withOpacity(0.1) : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: disciplinaFiltro,
                      isExpanded: true,
                      dropdownColor: esOscuro ? Colors.grey.shade900 : Colors.white,
                      items: ['Cubo 3x3', 'Cubo 2x2', 'Pyraminx'].map((String valor) {
                        return DropdownMenuItem<String>(
                          value: valor,
                          child: Text(valor, style: const TextStyle(fontWeight: FontWeight.bold)),
                        );
                      }).toList(),
                      onChanged: (nuevoValor) {
                        if (nuevoValor != null) {
                          uiNotifier.establecerDisciplina(nuevoValor);
                        }
                      },
                    ),
                  ),
                ),
              ),

              // Panel de Tarjetas KPI
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TarjetaKPI(
                            titulo: 'Mejor Tiempo',
                            valor: gestorEstadisticas.obtenerMejorTiempo(disciplinaFiltro),
                            icono: Icons.emoji_events_rounded,
                            colorAcento: Colors.amber.shade600,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TarjetaKPI(
                            titulo: 'Media Actual',
                            valor: gestorEstadisticas.obtenerMedia(disciplinaFiltro),
                            icono: Icons.analytics_rounded,
                            colorAcento: Colors.blue.shade400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: TarjetaKPI(
                            titulo: 'Último Tiempo',
                            valor: gestorEstadisticas.obtenerUltimoTiempo(disciplinaFiltro),
                            icono: Icons.timer_rounded,
                            colorAcento: Colors.purple.shade400,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: TarjetaKPI(
                            titulo: 'Peor Tiempo',
                            valor: gestorEstadisticas.obtenerPeorTiempo(disciplinaFiltro),
                            icono: Icons.trending_up_rounded,
                            colorAcento: Colors.red.shade400,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Gráfico de Rendimiento
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Container(
                    decoration: BoxDecoration(
                      color: esOscuro ? Colors.black26 : Colors.white70,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: esOscuro ? Colors.white12 : Colors.black12),
                    ),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Evolución Histórica',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: colorTexto.withOpacity(0.8),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Expanded(
                          child: GraficoTiempos(
                            tiempos: gestorEstadisticas.obtenerTiempos(disciplinaFiltro),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}