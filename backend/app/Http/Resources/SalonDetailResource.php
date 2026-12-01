<?php

namespace App\Http\Resources;

use App\Services\MessagingService;
use App\Services\ReviewService;
use App\Support\Media;
use App\Support\Thumbs;
use Illuminate\Http\Request;

/** Fiche salon complète. @mixin \App\Models\Salon */
class SalonDetailResource extends SalonResource
{
    public function toArray(Request $request): array
    {
        return array_merge(parent::toArray($request), [
            'description' => $this->description,
            'phone' => $this->phone,
            'address' => $this->address,
            'seats' => $this->seats,
            // « Répond en général en … » (§20) : médiane des 60 derniers jours, null avant 3 réponses.
            'response_minutes' => MessagingService::responseMinutes($this->resource),
            // Route publique : on lit le jeton s'il est fourni, sans l'exiger.
            'is_favorite' => ($user = auth('sanctum')->user())
                ? $user->favorites()->whereKey($this->id)->exists()
                : false,
            'price_from' => $this->services->min('price'),
            // Boutique (CONCEPTION §18) : la fiche montre l'onglet seulement s'il y a des articles.
            'products_count' => (int) ($this->products_count ?? 0),
            'photos' => $this->photos->map(fn ($p) => Media::url($p->path))->values(),
            'photo_thumbs' => $this->photos->map(fn ($p) => Thumbs::url($p->path))->values(),
            'opening_hours' => $this->openingHours->map(fn ($h) => [
                'weekday' => $h->weekday,
                'opens_at' => $h->opens_at,
                'closes_at' => $h->closes_at,
            ])->values(),
            'services' => $this->services->map(fn ($s) => [
                'id' => $s->id,
                'name' => $s->name,
                'description' => $s->description,
                'price' => $s->price,
                'duration_min' => $s->duration_min,
                'image' => Media::url($s->image),
                'category' => $s->category?->only(['id', 'name', 'slug']),
            ])->values(),
            'reviews' => $this->reviews->map(fn ($r) => [
                'id' => $r->id,
                'rating' => $r->rating,
                'comment' => $r->comment,
                'author' => ReviewService::displayName($r->user?->name), // prénom + initiale (V6)
                'created_at' => $r->created_at?->toIso8601ZuluString(),
                'reply' => $r->salon_reply,
            ])->values(),
        ]);
    }
}
