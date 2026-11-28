<?php

namespace App\Push;

use Illuminate\Support\Facades\Log;

/** Développement : le push est écrit dans le journal au lieu d'être envoyé. */
class LogPushSender implements PushSender
{
    public function send(array $tokens, array $message): array
    {
        Log::info('[push] '.$message['title'].' — '.$message['body'], ['devices' => count($tokens), 'data' => $message['data'] ?? []]);

        return [];
    }
}
