#!/usr/bin/env bash
# Détecte les valeurs de design écrites en dur hors des fichiers autorisés.
# Usage : bash tool/check-design-rules.sh   (depuis web/ ; code dans app/)
set -u

ALLOWED='^app/design/'
fail=0

check() {
  local pattern="$1" label="$2"
  local hits
  hits=$(grep -rnP "$pattern" app --include=*.{ts,tsx,js,jsx,css,html,vue,svelte,astro} 2>/dev/null | grep -vE "$ALLOWED" || true)
  if [ -n "$hits" ]; then
    echo "✗ $label"
    echo "$hits"
    echo
    fail=1
  fi
}

check '#[0-9a-fA-F]{3,8}\b'                       'Couleur hex en dur : utiliser var(--color-*)'
check '\b(rgb|rgba|hsl|hsla|oklch)\('              'Couleur fonctionnelle en dur : utiliser var(--color-*)'
check 'font-family\s*:(?!\s*var\()'                'Police en dur : utiliser var(--font-*)'
check 'border-radius\s*:\s*[0-9]'                  'Rayon en dur : utiliser var(--radius-*)'
check '(transition|animation)[^;]*\b[0-9.]+m?s\b'  'Durée en dur : utiliser var(--motion-base) ou motion.ts'
check '(₦|€|£|FCFA|XOF|XAF)'                       'Symbole monétaire en dur : utiliser formatMoney()'
check 'lorem ipsum'                                'Texte factice (lorem ipsum) : écrire un vrai contenu'

if [ "$fail" -eq 0 ]; then
  echo "✓ Aucune valeur de design en dur."
fi
exit "$fail"
