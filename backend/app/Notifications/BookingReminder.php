<?php

namespace App\Notifications;

use App\Models\Booking;

/** Client : rappel la veille (24 h) ou 2 h avant le rendez-vous. */
class BookingReminder extends BookingNotification
{
    public function __construct(Booking $booking, public string $kind)
    {
        parent::__construct($booking);
    }

    public function type(): string
    {
        return 'booking.reminder';
    }

    public function title(object $notifiable): string
    {
        return $this->kind === '2h'
            ? "Dans 2 heures chez {$this->salonName()}"
            : "Demain chez {$this->salonName()}";
    }

    public function body(object $notifiable): string
    {
        $address = $this->booking->salon?->address ? ' Adresse : '.$this->booking->salon->address.'.' : '';

        return $this->kind === '2h'
            ? sprintf('« %s » à %s.%s', $this->service(), self::time($this->booking->starts_at), $address)
            : sprintf('Rappel : « %s » le %s.%s Empêchement ? Prévenez le salon.', $this->service(), self::when($this->booking->starts_at), $address);
    }

    /** Un seul rappel par SMS, celui de la veille (N8). */
    public function sendsSms(): bool
    {
        return $this->kind === '24h';
    }

    public function toSms(object $notifiable): string
    {
        return self::sms(sprintf('GlowUp : rappel, RDV demain %s chez %s (%s). Empechement ? Prevenez le salon. Ref %s',
            self::time($this->booking->starts_at), $this->salonName(), $this->service(), $this->booking->reference));
    }
}
