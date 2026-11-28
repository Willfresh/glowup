<?php

namespace App\Notifications\Channels;

use App\Models\DeviceToken;
use App\Notifications\GlowNotification;
use App\Push\PushSender;

/** Canal push : envoie à tous les appareils du compte, oublie les jetons morts. */
class PushChannel
{
    public function __construct(private PushSender $sender) {}

    public function send(object $notifiable, GlowNotification $notification): void
    {
        $tokens = $notifiable->deviceTokens()->pluck('token')->all();
        if ($tokens === []) {
            return;
        }

        $invalid = $this->sender->send($tokens, $notification->toPush($notifiable));
        if ($invalid !== []) {
            DeviceToken::whereIn('token', $invalid)->delete();
        }
    }
}
