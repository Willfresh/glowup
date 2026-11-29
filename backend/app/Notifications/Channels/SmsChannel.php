<?php

namespace App\Notifications\Channels;

use App\Notifications\GlowNotification;
use App\Sms\SmsSender;

/** Canal SMS : au numéro du compte, ou au numéro donné (client ajouté par le salon). */
class SmsChannel
{
    public function __construct(private SmsSender $sender) {}

    public function send(object $notifiable, GlowNotification $notification): void
    {
        $phone = $notifiable->routeNotificationFor(self::class) ?? ($notifiable->phone ?? null);
        if (! $phone) {
            return;
        }
        $this->sender->send($phone, $notification->toSms($notifiable));
    }
}
