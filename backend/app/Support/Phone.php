<?php

namespace App\Support;

class Phone
{
    /** « +228 90 00 00 01 » → « +22890000001 ». */
    public static function normalize(?string $phone): ?string
    {
        if ($phone === null || trim($phone) === '') {
            return null;
        }

        return preg_replace('/[\s.\-()]/', '', $phone);
    }
}
