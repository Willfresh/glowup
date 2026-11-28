<?php

namespace App\Support;

/**
 * URL publique d'un fichier : chemin du disque `public`, ou URL absolue telle quelle.
 * Construite sur l'hôte de la requête (localhost, 10.0.2.2 pour l'émulateur, domaine en prod).
 */
class Media
{
    public static function url(?string $path): ?string
    {
        if (! $path) {
            return null;
        }

        return str_starts_with($path, 'http') ? $path : asset('storage/'.$path);
    }
}
