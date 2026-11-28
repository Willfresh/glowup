<?php

namespace App\Notifications;

use App\Models\Booking;

/** Notification qui porte sur un rendez-vous (lien vers sa fiche). */
abstract class BookingNotification extends GlowNotification
{
    public function __construct(public Booking $booking)
    {
        $this->sendAfterCommit();
    }

    public function link(): ?string
    {
        return '/booking/'.$this->booking->reference;
    }

    public function toArray(object $notifiable): array
    {
        return parent::toArray($notifiable) + ['booking' => $this->booking->reference];
    }

    public function toPush(object $notifiable): array
    {
        $push = parent::toPush($notifiable);
        $push['data']['booking'] = $this->booking->reference;

        return $push;
    }

    protected function webPath(): string
    {
        return '/rdv/'.$this->booking->reference;
    }

    protected function service(): string
    {
        return (string) $this->booking->service?->name;
    }

    protected function salonName(): string
    {
        return (string) $this->booking->salon?->name;
    }
}
