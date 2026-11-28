#!/usr/bin/env bash
# Détecte les valeurs de design écrites en dur hors des dossiers autorisés.
# Usage : bash tool/check_design_rules.sh   (à lancer depuis la racine du projet)
set -u

ALLOWED='^lib/core/(theme|money|config|motion)/'
fail=0

check() {
  local pattern="$1" label="$2"
  local hits
  hits=$(grep -rnP "$pattern" lib --include=*.dart | grep -vE "$ALLOWED" || true)
  if [ -n "$hits" ]; then
    echo "✗ $label"
    echo "$hits"
    echo
    fail=1
  fi
}

check 'Color\(0x'                          'Couleur en dur : utiliser context.colors'
check 'Colors\.(?!transparent)'            'Colors.* interdit (sauf Colors.transparent) : utiliser context.colors'
check 'fontSize\s*:'                       'Taille de police en dur : utiliser Theme.of(context).textTheme'
check 'Duration\((milliseconds|seconds)'   'Durée en dur : utiliser AppDurations'
check '(?<![A-Za-z])Curves\.'                         'Courbe en dur : utiliser AppCurves'
check 'BorderRadius\.circular\(\s*[0-9]'   'Rayon en dur : utiliser AppRadius'
check '(₦|€|£|FCFA|XOF|XAF)'               'Symbole ou code monétaire en dur : utiliser MoneyFormatter'

if [ "$fail" -eq 0 ]; then
  echo "✓ Aucune valeur de design en dur."
fi
exit "$fail"
