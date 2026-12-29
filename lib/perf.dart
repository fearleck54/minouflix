import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Famille d'appareil. « tv » = Android TV / Google TV / Fire TV (télécommande, mises en page de salon) ;
/// tout le reste (iPhone, iPad, téléphones et tablettes Android) est tactile et reçoit exactement le même traitement et les mêmes fonctions.
class Device {
  static bool tv = false;
  static bool get touch => !tv;
}

/// qualité d'affichage : ne change que l'apparence, jamais les fonctions ni la qualité vidéo
enum Quality { light, standard, premium }

class Perf {
  /// mémoire totale de l'appareil en Mo (0 = inconnue), lue au démarrage sur Android
  static int ramMb = 0;
  /// largeur maximale que l'écran de la télé sait afficher (0 = inconnue) : un projecteur 1080p ne doit pas recevoir de la 4K
  static int maxW = 0;
  /// le choix du niveau et les effets Premium n'existent que sur Android (iPhone inchangé)
  static bool android = !kIsWeb && Platform.isAndroid;
  /// choix fait dans les réglages ('' = niveau recommandé pour l'appareil)
  static String choice = '';

  static Quality get recommended {
    if (ramMb <= 0) return Device.tv ? Quality.light : Quality.standard;
    if (ramMb < 1600) return Quality.light;
    return android && !Device.tv && ramMb >= 2700 ? Quality.premium : Quality.standard;      // télé : puce graphique souvent faible, Premium seulement au choix
  }

  static Quality get level => !android ? recommended : (Quality.values.asNameMap()[choice] ?? recommended);

  /// effets visuels
  static bool get lite => level == Quality.light;
  static bool get rich => android && level == Quality.premium;
  /// verre dépoli (flou de ce qui est derrière) : Premium sur Android, comme avant ailleurs
  static bool get blur => !lite && (!android || (rich && !Device.tv));
  /// Premium sur un appareil qui a la mémoire pour les grandes images
  static bool get hd => rich && ramMb >= 2700;

  /// limites de mémoire : liées à l'appareil, pas au niveau choisi
  static bool get tight => ramMb > 0 && ramMb < 1300;
  static bool get small => Device.tv || (ramMb > 0 && ramMb < 1600);

  static Future<void> detect() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      for (final l in await File('/proc/meminfo').readAsLines()) {
        if (l.startsWith('MemTotal:')) {
          ramMb = (int.parse(l.replaceAll(RegExp(r'[^0-9]'), '')) / 1024).round();
          break;
        }
      }
    } catch (_) {}
  }

  /// images décodées gardées en mémoire (Mo)
  static int get imageCacheMb => tight ? 20 : (lite ? 24 : (hd ? 128 : (small ? (rich ? 80 : 56) : 100)));

  static void tuneImageCache() {
    PaintingBinding.instance.imageCache
      ..maximumSizeBytes = imageCacheMb << 20
      ..maximumSize = tight ? 70 : (lite ? 100 : (small && !hd ? (rich ? 300 : 220) : 1000));
  }

  /// largeur de décodage d'une image (pixels)
  static int img(int w) => lite ? (w * 0.6).round() : (rich && ramMb >= 1800 ? (w * 1.25).round() : w);
}
