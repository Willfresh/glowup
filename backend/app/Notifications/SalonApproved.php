<?php

namespace App\Notifications;

use App\Models\Salon;

/** Propriétaire : le salon est validé et visible des clients. */
class SalonApproved extends GlowNotification
{
    public function __construct(public Salon $salon)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'salon.approved';
    }

    public function title(object $notifiable): string
    {
        return "{$this->salon->name} est en ligne";
    }

    public function body(object $notifiable): string
    {
        return 'Votre salon a été validé par GlowUp : les clientes peuvent maintenant le trouver et réserver.';
    }

    public function link(): ?string
    {
        return '/pro/salon';
    }
}
