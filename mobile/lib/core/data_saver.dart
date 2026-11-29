import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Économiseur de données (CONCEPTION §15, U3) : photos allégées partout et
/// cartes chargées seulement à la demande. Les listes utilisent toujours des
/// vignettes ; ce réglage allège aussi les fiches.
class DataSaverController extends Notifier<bool> {
  static const _key = 'data_saver';
  final _storage = const FlutterSecureStorage();

  @override
  bool build() {
    Future(() async {
      try {
        if (await _storage.read(key: _key) == '1') state = true;
      } catch (_) {
        // Stockage illisible : réglage par défaut.
      }
    });
    return false;
  }

  Future<void> set(bool on) async {
    state = on;
    try {
      await _storage.write(key: _key, value: on ? '1' : '0');
    } catch (_) {
      // Le réglage vaut pour cette session.
    }
  }
}

final dataSaverProvider = NotifierProvider<DataSaverController, bool>(DataSaverController.new);
