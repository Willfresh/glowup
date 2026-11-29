<?php

namespace App\Http\Resources;

use App\Support\Media;
use App\Support\Thumbs;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Carte salon (listes / recherche). @mixin \App\Models\Salon */
class SalonResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'slug' => $this->slug,
            'name' => $this->name,
            'type' => $this->type,
            'city' => $this->city,
            'district' => $this->district,
            'cover' => Media::url($this->cover),
            'cover_thumb' => Thumbs::url($this->cover), // listes : vignette légère (U3)
            'latitude' => $this->latitude,
            'longitude' => $this->longitude,
            'location_exact' => (bool) $this->location_exact,
            'rating_avg' => round((float) $this->rating_avg, 1),
            'rating_count' => (int) $this->rating_count,
            'price_from' => isset($this->price_from) ? (int) $this->price_from : null,
            'distance_km' => $this->when(isset($this->distance_km), fn () => $this->distance_km),
        ];
    }
}
