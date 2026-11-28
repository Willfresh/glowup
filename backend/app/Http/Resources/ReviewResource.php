<?php

namespace App\Http\Resources;

use App\Services\ReviewService;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Avis public : prénom + initiale de l'auteur, réponse du salon (V6). @mixin \App\Models\Review */
class ReviewResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'rating' => $this->rating,
            'comment' => $this->comment,
            'author' => ReviewService::displayName($this->user?->name),
            'service' => $this->whenLoaded('booking', fn () => $this->booking->service?->name),
            'created_at' => $this->created_at?->toIso8601ZuluString(),
            'reply' => $this->salon_reply,
            'replied_at' => $this->replied_at?->toIso8601ZuluString(),
        ];
    }
}
