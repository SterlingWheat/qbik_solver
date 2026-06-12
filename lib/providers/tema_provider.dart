import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifier que maneja el estado del tema (Claro u Oscuro).
class TemaNotifier extends Notifier<bool> {
  @override
  bool build() {
    // Inicia en true (tema oscuro) como en tu app original
    return true; 
  }

  /// Establece explícitamente el tema
  void establecerTemaOscuro(bool valor) {
    state = valor;
  }

  /// Alterna entre claro y oscuro
  void alternarTema() {
    state = !state;
  }
}

/// Provider global con la sintaxis óptima para Riverpod 3.x
final temaProvider = NotifierProvider<TemaNotifier, bool>(TemaNotifier.new);

/// Provider derivado para inyectar directamente en MaterialApp.router
final themeModeProvider = Provider<ThemeMode>((ref) {
  final esOscuro = ref.watch(temaProvider);
  return esOscuro ? ThemeMode.dark : ThemeMode.light;
});