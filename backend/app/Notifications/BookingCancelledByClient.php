<?php

namespace App\Notifications;

/** Salon : la cliente a annulé, le créneau est libéré. */
class BookingCancelledByClient extends BookingNotification
{
    public function type(): string
    {
        return 'booking.cancelled_by_client';
    }

    public function title(object $notifiable): string
    {
        return 'Rendez-vous annulé par la cliente';
    }

    public function body(object $notifiable): string
    {
        $reason = $this->booking->cancel_reason ? ' Motif : '.$this->booking->cancel_reason : '';

        return sprintf('%s a annulé « %s » du %s. Le créneau est de nouveau libre.%s',
            $this->booking->user?->name, $this->service(), self::when($this->booking->starts_at), $reason);
    }

    public function pushBody(object $notifiable): string
    {
        return sprintf('« %s » du %s est annulé. Le créneau est de nouveau libre.', $this->service(), self::when($this->booking->starts_at));
    }
}
