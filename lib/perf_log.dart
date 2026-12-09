import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'journal.dart';

/// mesure de fluidité et de mémoire, notée dans le journal (Réglages › Aide › Voir le journal) : images lentes (> 120 ms), mémoire élevée
class PerfLog {
  static int _slow = 0, _worst = 0;
  static int _frames = 0, _over17 = 0, _over34 = 0, _sumMs = 0, _sumBuild = 0, _sumRaster = 0;
  static String screen = 'accueil';      // écran en cours (onglet, fenêtre…) : le bilan dit où ça saccade
  static final Map<String, List<int>> _by = {};      // écran → [images, saccades > 34 ms]
  static DateTime _lastStat = DateTime.fromMillisecondsSinceEpoch(0);
  static DateTime _lastLine = DateTime.fromMillisecondsSinceEpoch(0);

  static int get rssMb {
    try {
      return (ProcessInfo.currentRss / 1048576).round();
    } catch (_) {
      return 0;
    }
  }

  static void start() {
    if (kIsWeb) return;
    SchedulerBinding.instance.addTimingsCallback((ts) {
      for (final t in ts) {
        final ms = t.totalSpan.inMilliseconds;
        _frames++;
        _sumMs += ms;
        _sumBuild += t.buildDuration.inMicroseconds;
        _sumRaster += t.rasterDuration.inMicroseconds;
        final b = _by.putIfAbsent(screen, () => [0, 0]);
        b[0]++;
        if (ms > 34) b[1]++;
        if (ms > 17) _over17++;
        if (ms > 34) _over34++;
        if (ms > 120) {
          _slow++;
          if (ms > _worst) _worst = ms;
        }
      }
      final now = DateTime.now();
      // 09/12 : bilan de fluidité chaque minute d'utilisation (images > 17 ms = pas à 60 i/s ; > 34 ms = saccade visible)
      if (_frames >= 120 && now.difference(_lastStat) > const Duration(seconds: 60)) {
        final par = _by.entries.where((e) => e.value[0] >= 30).map((e) => '${e.key} ${(100 * e.value[1] / e.value[0]).toStringAsFixed(0)} %').join(', ');
        Journal.add('Fluidité : ${(100 - 100 * _over17 / _frames).round()} % des images à temps, ${(100 * _over34 / _frames).toStringAsFixed(1)} % de saccades, moyenne ${(_sumMs / _frames).toStringAsFixed(1)} ms (construction ${(_sumBuild / _frames / 1000).toStringAsFixed(1)}, dessin ${(_sumRaster / _frames / 1000).toStringAsFixed(1)}) sur $_frames images, mémoire ${rssMb} Mo · saccades par écran : $par');
        _by.clear();
        _frames = 0;
        _over17 = 0;
        _over34 = 0;
        _sumMs = 0;
        _sumBuild = 0;
        _sumRaster = 0;
        _lastStat = now;
      }
      if (_slow > 0 && now.difference(_lastLine) > const Duration(seconds: 30)) {
        Journal.add('Fluidité : $_slow images lentes (> 120 ms), la pire $_worst ms, mémoire ${rssMb} Mo');
        _slow = 0;
        _worst = 0;
        _lastLine = now;
      }
    });
    Timer.periodic(const Duration(minutes: 5), (_) {
      final m = rssMb;
      if (m > 350) Journal.add('Mémoire élevée : $m Mo');
    });
  }
}
