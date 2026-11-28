<?php

namespace App\Notifications;

/** Salon : une cliente vient de réserver et de payer. */
class NewBooking extends BookingNotification
{
    public function type(): string
    {
        return 'booking.new';
    }

    public function title(object $notifiable): string
    {
        return 'Nouveau rendez-vous';
    }

    public function body(object $notifiable): string
    {
        return sprintf('%s a réservé « %s » le %s (%s, déjà payé).',
            $this->booking->user?->name, $this->service(), self::when($this->booking->starts_at), self::money($this->booking->price));
    }

    /** Sur l'écran verrouillé : ni nom ni téléphone de la cliente (N3). */
    public function pushBody(object $notifiable): string
    {
        return sprintf('« %s » le %s, déjà payé.', $this->service(), self::when($this->booking->starts_at));
    }
}
