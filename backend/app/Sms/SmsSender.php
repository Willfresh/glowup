<?php

namespace App\Sms;

/**
 * Envoi de SMS. Le reste de l'application ne connaît que cette interface :
 * brancher un fournisseur (agrégateur local, Twilio…) = une classe de plus.
 */
interface SmsSender
{
    /** @return bool envoyé (ou accepté par le fournisseur) */
    public function send(string $phone, string $text): bool;
}
