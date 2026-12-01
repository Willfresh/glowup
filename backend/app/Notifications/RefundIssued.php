<?php

namespace App\Notifications;

/** Client : l'équipe GlowUp a effectué le remboursement. */
class RefundIssued extends BookingNotification
{
    public function category(): ?string
    {
        return null;
    }

    public function type(): string
    {
        return 'booking.refunded';
    }

    public function title(object $notifiable): string
    {
        return 'Remboursement effectué';
    }

    public function body(object $notifiable): string
    {
        return sprintf('GlowUp vous a remboursé %s pour « %s » chez %s.',
            self::money($this->booking->price), $this->service(), $this->salonName());
    }
}
