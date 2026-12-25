import 'package:flutter_test/flutter_test.dart';
import 'package:minouflix/exo_engine.dart';
import 'package:minouflix/store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await Store.init();
  });

  test('extension d\'une adresse de flux', () {
    expect(ExoEngine.extOf('http://h:80/series/u/p/366028.avi'), 'avi');
    expect(ExoEngine.extOf('http://h/movie/u/p/12.MKV?x=1'), 'mkv');
    expect(ExoEngine.extOf('http://h/live/u/p/9.m3u8'), 'm3u8');
    expect(ExoEngine.extOf('http://h/stream/abc'), '');
  });

  test('télé : image décodée par l\'appli pour les vieux formats seulement', () {
    expect(ExoEngine.softVideo('http://h/series/u/p/366042.avi'), isTrue);
    expect(ExoEngine.softVideo('http://h/series/u/p/366080.m4v'), isFalse);
    expect(ExoEngine.softVideo('http://h/movie/u/p/1.mkv'), isFalse);
  });

  test('les formats anciens partent sur mpv, les autres sur ExoPlayer', () {
    for (final e in ['avi', 'wmv', 'mpg', 'flv', 'divx', 'vob']) {
      expect(ExoEngine.prefersMpv('http://h/series/u/p/1.$e'), isTrue, reason: e);
    }
    for (final e in ['mp4', 'mkv', 'mov', 'webm', 'ts', 'm3u8', 'm4v']) {
      expect(ExoEngine.prefersMpv('http://h/movie/u/p/1.$e'), isFalse, reason: e);
    }
  });

  test('clé de fichier : jamais l\'identifiant ni le mot de passe de l\'abonnement', () {
    final k = ExoEngine.fileKey('http://h:80/series/monlogin/monmotdepasse/366028.avi');
    expect(k, 'series/366028.avi');
    expect(k.contains('monlogin') || k.contains('monmotdepasse'), isFalse);
    final k2 = ExoEngine.fileKey('http://srv.exemple/a/b/film.mp4');
    expect(k2.startsWith('u'), isTrue);
  });

  test('un échec d\'ExoPlayer est retenu pour CE fichier seulement', () {
    const a = 'http://h/movie/u/p/100.mkv', b = 'http://h/movie/u/p/101.mkv';
    expect(ExoEngine.prefersMpv(a), isFalse);
    ExoEngine.markBad(a);
    expect(ExoEngine.prefersMpv(a), isTrue);
    expect(ExoEngine.prefersMpv(b), isFalse);
    expect(Store.str('exo_bad').contains('monlogin'), isFalse);
  });
}
