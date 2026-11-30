<?php

namespace App\Http\Resources;

use App\Models\Booking;
use App\Services\ReviewService;
use App\Support\Media;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin Booking */
class BookingResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        $payment = $this->relationLoaded('payments') ? $this->payments->sortByDesc('id')->first() : null;
        $freeUntil = $this->starts_at->copy()->subHours((int) config('glowup.free_cancellation_hours'));

        return [
            'reference' => $this->reference,
            'status' => $this->status,
            'payment_status' => $this->payment_status,
            'price' => $this->price,
            'starts_at' => $this->starts_at->toIso8601ZuluString(),
            'note' => $this->note,
            'ends_at' => $this->ends_at->toIso8601ZuluString(),
            'expires_at' => $this->expires_at?->toIso8601ZuluString(),
            'cancelled_at' => $this->cancelled_at?->toIso8601ZuluString(),
            'can_cancel' => $this->status === 'pending_payment'
                || ($this->status === 'confirmed' && now()->lessThanOrEqualTo($freeUntil)),
            // Avis : possible sur un RDV honoré, une fois, dans les 30 jours.
            'can_review' => $this->review === null && app(ReviewService::class)->blocker($this->resource) === null,
            'review' => $this->review ? ['rating' => $this->review->rating, 'comment' => $this->review->comment] : null,
            'salon' => $this->whenLoaded('salon', fn () => [
                'slug' => $this->salon->slug,
                'name' => $this->salon->name,
                'type' => $this->salon->type,
                'city' => $this->salon->city,
                'district' => $this->salon->district,
                'address' => $this->salon->address,
                'phone' => $this->salon->phone,
                'cover' => Media::url($this->salon->cover),
            ]),
            'service' => $this->whenLoaded('service', fn () => [
                'id' => $this->service->id,
                'name' => $this->service->name,
                'duration_min' => $this->service->duration_min,
            ]),
            'payment' => $payment ? new PaymentResource($payment) : null,
        ];
    }
}
