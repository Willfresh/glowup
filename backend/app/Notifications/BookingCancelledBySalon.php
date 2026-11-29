<?php

namespace App\Notifications;

/** Client : le salon a annulé (motif obligatoire), remboursement si payé. */
class BookingCancelledBySalon extends BookingNotification
{
    public function type(): string
    {
        return 'booking.cancelled_by_salon';
    }

    public function title(object $notifiable): string
    {
        return "{$this->salonName()} a annulé votre rendez-vous";
    }

    public function body(object $notifiable): string
    {
        $refund = $this->booking->payment_status === 'refund_due'
            ? ' GlowUp vous rembourse '.self::money($this->booking->price).'.'
            : '';

        return sprintf('Votre rendez-vous « %s » du %s est annulé. Motif : %s.%s',
            $this->service(), self::when($this->booking->starts_at), rtrim((string) $this->booking->cancel_reason, '.'), $refund);
    }

    public function sendsSms(): bool
    {
        return true;
    }

    public function toSms(object $notifiable): string
    {
        $refund = $this->booking->payment_status === 'refund_due' ? ' Vous serez rembourse.' : '';

        return self::sms(sprintf('GlowUp : %s a annule votre RDV du %s.%s Ref %s',
            $this->salonName(), $this->shortWhen(), $refund, $this->booking->reference));
    }
}
