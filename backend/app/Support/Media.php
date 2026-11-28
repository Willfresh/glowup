<?php

namespace App\Support;

use Illuminate\Support\Facades\Storage;

/** URL publique d'un fichier : chemin du disque `public`, ou URL absolue telle quelle. */
class Media
{
    public static function url(?string $path): ?string
    {
        if (! $path) {
            return null;
        }

        return str_starts_with($path, 'http') ? $path : Storage::disk('public')->url($path);
    }
}
