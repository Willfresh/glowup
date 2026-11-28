import 'dart:math' as math;

import 'package:intl/intl.dart';

import '../config/app_config.dart';

class _Currency {
  const _Currency(this.symbol, this.decimals, {this.symbolAfter = false});

  final String symbol;
  final int decimals;
  final bool symbolAfter;
}

/// Formatage unique des prix. Les montants sont des **entiers dans la plus petite unité**
/// (centimes, ou unité entière pour les devises sans décimales comme XOF/XAF).
///
/// Ajouter une devise = ajouter une ligne dans `_currencies`.
class MoneyFormatter {
  MoneyFormatter({
    String currencyCode = AppConfig.currencyCode,
    String locale = AppConfig.locale,
  })  : currencyCode = currencyCode.toUpperCase(),
        _currency = _currencies[currencyCode.toUpperCase()] ??
            _Currency(currencyCode.toUpperCase(), 2, symbolAfter: true),
        _locale = locale;

  final String currencyCode;
  final _Currency _currency;
  final String _locale;

  static const Map<String, _Currency> _currencies = {
    'XOF': _Currency('FCFA', 0, symbolAfter: true),
    'XAF': _Currency('FCFA', 0, symbolAfter: true),
    'USD': _Currency(r'$', 2),
    'EUR': _Currency('€', 2, symbolAfter: true),
    'GBP': _Currency('£', 2),
    'NGN': _Currency('₦', 0),
    'GHS': _Currency('GH₵', 2),
    'KES': _Currency('KSh', 2),
    'MAD': _Currency('MAD', 2, symbolAfter: true),
    'CAD': _Currency(r'CA$', 2),
  };

  /// Symbole affiché de la devise (ex. « FCFA », « € »), pour les libellés
  /// de champs : « Prix (FCFA) ».
  String get symbol => _currency.symbol;

  /// Nombre de décimales de la devise (0 pour XOF/XAF).
  int get decimals => _currency.decimals;

  /// Convertit un montant exprimé en unité principale (ex. 18500 FCFA, 12.5 USD)
  /// vers l'entier en plus petite unité.
  int toMinor(num major) => (major * math.pow(10, decimals)).round();

  /// Formate un montant donné en plus petite unité. Ex. `format(1850000)`.
  String format(int minor) {
    final negative = minor < 0;
    final value = minor.abs() / math.pow(10, decimals);
    final pattern = _currency.symbolAfter ? '#,##0 ¤' : '¤#,##0';
    final formatter = NumberFormat.currency(
      locale: _locale,
      symbol: _currency.symbol,
      decimalDigits: decimals,
      customPattern: decimals > 0
          ? pattern.replaceFirst('#,##0', '#,##0.${'0' * decimals}')
          : pattern,
    );
    final text = formatter.format(value);
    return negative ? '−$text' : text;
  }

  /// Version compacte pour les petits espaces. Ex. 1 850 000 → `1,9 M`.
  String compact(int minor) {
    final value = minor / math.pow(10, decimals);
    final n = NumberFormat.compact(locale: _locale).format(value);
    return _currency.symbolAfter
        ? '$n ${_currency.symbol}'
        : '${_currency.symbol}$n';
  }
}
