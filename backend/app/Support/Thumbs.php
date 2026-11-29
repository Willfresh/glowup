<?php

namespace App\Support;

use Illuminate\Support\Facades\Storage;
use Throwable;

/**
 * Vignettes JPEG légères (640 px de large) pour les listes et les galeries :
 * une carte de salon pèse ~30 Ko au lieu de plusieurs centaines (U3).
 * La photo d'origine reste servie en plein écran.
 */
class Thumbs
{
    public const WIDTH = 640;

    private const QUALITY = 72;

    /** Chemin de la vignette sur le disque `public` (même nom, en .jpg, sous thumbs/). */
    public static function pathFor(string $path): string
    {
        return 'thumbs/'.preg_replace('/\.\w+$/', '.jpg', $path);
    }

    /** Crée la vignette si besoin. Sans effet (et sans erreur) si l'image est illisible. */
    public static function make(string $path): ?string
    {
        $disk = Storage::disk('public');
        if (str_starts_with($path, 'http') || ! $disk->exists($path)) {
            return null;
        }
        $target = self::pathFor($path);
        if ($disk->exists($target)) {
            return $target;
        }
        try {
            $src = imagecreatefromstring($disk->get($path));
            if (! $src) {
                return null;
            }
            $w = imagesx($src);
            $h = imagesy($src);
            $tw = min(self::WIDTH, $w);
            $th = (int) round($h * $tw / $w);
            $dst = imagecreatetruecolor($tw, $th);
            imagecopyresampled($dst, $src, 0, 0, 0, 0, $tw, $th, $w, $h);
            ob_start();
            imagejpeg($dst, null, self::QUALITY);
            $disk->put($target, (string) ob_get_clean());

            return $target;
        } catch (Throwable) {
            return null;
        }
    }

    /** URL de la vignette si elle existe, sinon de l'image d'origine. */
    public static function url(?string $path): ?string
    {
        if (! $path || str_starts_with($path, 'http')) {
            return Media::url($path);
        }
        $thumb = self::pathFor($path);

        return Media::url(Storage::disk('public')->exists($thumb) ? $thumb : $path);
    }
}
