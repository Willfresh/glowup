import 'package:flutter/material.dart';

/// Unique endroit où vivent les paramètres du projet.
/// Changer ces valeurs re-thématise et re-localise toute l'app.
class AppConfig {
  const AppConfig._();

  /// Nom affiché (wordmark).
  static const String appName = 'GlowUp';

  /// Couleur principale (charte GlowUp : Café). Toute la palette en dérive.
  static const Color primaryColor = Color(0xFF7B4B2A);

  /// Charte GlowUp (cahier des charges §7) : en mode clair, le fond est le
  /// Beige et l'encre le Noir doux, au lieu des neutres dérivés du kit.
  /// (Mettre `null` dans buildAppTheme pour revenir aux neutres dérivés.)
  static const Color lightBackground = Color(0xFFF5EBDC);
  static const Color lightInk = Color(0xFF2B2B2B);

  /// Écart assumé au kit : couleur SECONDAIRE DÉCORATIVE (rose poudré).
  /// Jamais pour une action (bouton, navigation, texte courant) : favoris,
  /// étoiles d'avis, badges promo/nouveau, catégorie soins, illustrations.
  static const Color decorColor = Color(0xFFD9A99B);

  /// Titres en serif (Playfair Display embarquée) : ton élégant/beauté.
  static const bool serifHeadings = true;

  /// Code devise ISO 4217 : XOF, XAF, USD, EUR, NGN, GHS, MAD…
  static const String currencyCode = 'XOF';

  /// Locale pour les nombres, dates et textes : fr_SN, fr_FR, en_US, en_NG…
  static const String locale = 'fr_TG';
}

/// Délai max d'une demande de position GPS (repli sur la dernière position
/// connue au-delà) : le GPS ne doit jamais bloquer l'interface.
const Duration kGpsTimeout = Duration(seconds: 15);

/// Délais HTTP de l'API (connexion / réception).
const Duration kApiConnectTimeout = Duration(seconds: 8);
const Duration kApiReceiveTimeout = Duration(seconds: 15);

/// Site public (pages légales, suppression de compte). Émulateur : la machine hôte.
/// Surcharge : `--dart-define=WEB_URL=https://glowup.tg`.
const String kWebUrl = String.fromEnvironment('WEB_URL', defaultValue: 'http://10.0.2.2:3010');

/// Messagerie sans temps réel (CONCEPTION §16) : conversation ouverte, et pastille des non lus.
const Duration kChatPollInterval = Duration(seconds: 5);
const Duration kUnreadPollInterval = Duration(seconds: 30);

/// Vérification du statut d'un paiement mobile en attente, et tic du compte à rebours.
const Duration kPaymentPollInterval = Duration(seconds: 3);

/// Suivi d'une commande ouverte (boutique) : assez fréquent pour voir la confirmation du salon.
const Duration kOrderPollInterval = Duration(seconds: 15);
const Duration kSecondTick = Duration(seconds: 1);

/// Rafraîchissement du compteur de notifications (en attendant le push Firebase).
const Duration kNotificationPoll = Duration(seconds: 60);
