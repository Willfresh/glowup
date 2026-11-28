<?php

namespace App\Push;

interface PushSender
{
    /**
     * Envoie un message à des appareils.
     *
     * @param  list<string>  $tokens
     * @param  array{title: string, body: string, data?: array<string, string>}  $message
     * @return list<string> jetons invalides (appareil désinstallé…) à supprimer
     */
    public function send(array $tokens, array $message): array;
}
