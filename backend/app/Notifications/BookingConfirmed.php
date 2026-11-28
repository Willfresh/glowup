<?php

namespace App\Notifications;

/** Client : le paiement est validé, le rendez-vous est confirmé. */
class BookingConfirmed extends BookingNotification
{
    public function type(): string
    {
        return 'booking.confirmed';
    }

    public function title(object $notifiable): string
    {
        return "C'est réservé chez {$this->salonName()}";
    }

    public function body(object $notifiable): string
    {
        return sprintf('%s le %s. Montant payé : %s. Référence %s.',
            $this->service(), self::when($this->booking->starts_at), self::money($this->booking->price), $this->booking->reference);
    }
}
