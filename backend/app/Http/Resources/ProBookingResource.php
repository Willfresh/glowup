<?php

namespace App\Http\Resources;

use App\Models\Booking;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Réservation vue par le salon : contact du client inclus (S9 — uniquement
 * pour les RDV de ce salon, jamais dans l'API publique).
 *
 * @mixin Booking
 */
class ProBookingResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'reference' => $this->reference,
            'status' => $this->status,
            'payment_status' => $this->payment_status,
            'price' => $this->price,
            'starts_at' => $this->starts_at->toIso8601ZuluString(),
            'ends_at' => $this->ends_at->toIso8601ZuluString(),
            'cancelled_at' => $this->cancelled_at?->toIso8601ZuluString(),
            'cancelled_by' => $this->cancelled_by,
            'cancel_reason' => $this->cancel_reason,
            'note' => $this->note, // C7 : visible du seul salon concerné
            'source' => $this->source ?? 'app',
            // Compte client, ou nom et téléphone saisis par le salon (S11).
            'client' => [
                'name' => $this->user?->name ?? $this->client_name,
                'phone' => $this->user?->phone ?? $this->client_phone,
                'photo' => Media::url($this->user?->photo),
                // H7 : profil beauté seulement si la cliente l'a accepté.
                'beauty_profile' => $this->user?->share_beauty_profile && $this->user->beauty_profile ? $this->user->beauty_profile : null,
            ],
            'service' => $this->whenLoaded('service', fn () => [
                'id' => $this->service->id,
                'name' => $this->service->name,
                'duration_min' => $this->service->duration_min,
            ]),
        ];
    }
}
