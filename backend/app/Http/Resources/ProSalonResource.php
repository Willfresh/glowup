<?php

namespace App\Http\Resources;

use App\Models\Salon;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Mon salon, vu par son propriétaire (prestations masquées et fermetures incluses). @mixin \App\Models\Salon */
class ProSalonResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'slug' => $this->slug,
            'name' => $this->name,
            'type' => $this->type,
            'description' => $this->description,
            'away_message' => $this->away_message,
            'default_away_message' => Salon::DEFAULT_AWAY_MESSAGE,
            'phone' => $this->phone,
            'city' => $this->city,
            'district' => $this->district,
            'address' => $this->address,
            'latitude' => $this->latitude,
            'longitude' => $this->longitude,
            'location_exact' => (bool) $this->location_exact,
            'seats' => $this->seats,
            'status' => $this->status,
            'rejection_reason' => $this->rejection_reason,
            'rating_avg' => round((float) $this->rating_avg, 1),
            'rating_count' => (int) $this->rating_count,
            'cover' => Media::url($this->cover),
            'photos' => $this->photos->map(fn ($p) => ['id' => $p->id, 'url' => Media::url($p->path)])->values(),
            'opening_hours' => $this->openingHours->map(fn ($h) => [
                'weekday' => $h->weekday,
                'opens_at' => $h->opens_at,
                'closes_at' => $h->closes_at,
            ])->values(),
            'closures' => $this->closures->sortBy('date')->map(fn ($c) => [
                'id' => $c->id,
                'date' => substr((string) $c->date, 0, 10),
                'reason' => $c->reason,
            ])->values(),
            'services' => ProServiceResource::collection($this->services),
        ];
    }
}
