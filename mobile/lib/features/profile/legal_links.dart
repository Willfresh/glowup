import 'package:flutter/material.dart';
import 'package:iconsax_plus/iconsax_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/theme.dart';

/// Pages légales du site (CONCEPTION §17), ouvertes dans le navigateur.
Future<void> openLegal(String path) =>
    launchUrl(Uri.parse('$kWebUrl$path'), mode: LaunchMode.externalApplication);

/// Bloc « Informations » : conditions, confidentialité, mentions légales.
class LegalLinks extends StatelessWidget {
  const LegalLinks({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = Theme.of(context).textTheme;
    Widget row(String label, String path) => ListTile(
      dense: true,
      title: Text(label, style: t.bodyMedium),
      trailing: Icon(IconsaxPlusLinear.export_3, size: 16, color: c.inkMuted),
      onTap: () => openLegal(path),
    );
    return Container(
      decoration: BoxDecoration(color: c.surface, borderRadius: AppRadius.content),
      child: Column(
        children: [
          row("Conditions d'utilisation", '/cgu'),
          row('Confidentialité', '/confidentialite'),
          row('Mentions légales', '/mentions-legales'),
        ],
      ),
    );
  }
}
