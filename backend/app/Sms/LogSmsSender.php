<?php

namespace App\Sms;

use Illuminate\Support\Facades\Log;

/** Développement, et tant qu'aucun fournisseur n'est choisi : le SMS est écrit dans le journal. */
class LogSmsSender implements SmsSender
{
    public function send(string $phone, string $text): bool
    {
        // N3 : le numéro est masqué dans le journal.
        Log::info('[sms] '.substr($phone, 0, 4).'…'.substr($phone, -2).' — '.$text);

        return true;
    }
}
