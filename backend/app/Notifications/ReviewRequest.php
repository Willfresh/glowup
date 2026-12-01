<?php

namespace App\Notifications;

/** Client : le salon a marqué le RDV terminé, on lui demande son avis. */
class ReviewRequest extends BookingNotification
{
    public function category(): ?string
    {
        return 'reviews';
    }

    public function type(): string
    {
        return 'review.request';
    }

    public function title(object $notifiable): string
    {
        return "Comment s'est passé votre rendez-vous ?";
    }

    public function body(object $notifiable): string
    {
        return sprintf('Donnez une note à « %s » chez %s : votre avis aide les autres clientes à choisir.', $this->service(), $this->salonName());
    }
}
