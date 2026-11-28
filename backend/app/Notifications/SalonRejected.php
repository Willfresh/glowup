<?php

namespace App\Notifications;

use App\Models\Salon;

/** Propriétaire : la fiche est refusée, avec le motif à corriger. */
class SalonRejected extends GlowNotification
{
    public function __construct(public Salon $salon)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'salon.rejected';
    }

    public function title(object $notifiable): string
    {
        return 'Votre fiche salon est à compléter';
    }

    public function body(object $notifiable): string
    {
        return sprintf('%s n\'a pas encore été validé. Motif : %s Corrigez la fiche dans votre espace pro : elle repartira en vérification.',
            $this->salon->name, rtrim((string) $this->salon->rejection_reason, '.').'.');
    }

    public function link(): ?string
    {
        return '/pro/salon';
    }
}
