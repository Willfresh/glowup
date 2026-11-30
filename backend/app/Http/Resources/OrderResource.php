<?php

namespace App\Http\Resources;

use App\Support\Media;
use App\Support\Thumbs;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * Commande vue par la cliente ou par le salon (`forSalon`). Le salon voit en plus
 * le nom et le téléphone de la cliente. @mixin \App\Models\Order
 */
class OrderResource extends JsonResource
{
    public bool $forSalon = false;

    public static function forSalon(mixed $resource): self
    {
        $r = new self($resource);
        $r->forSalon = true;

        return $r;
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'reference' => $this->reference,
            'status' => $this->status,
            'fulfillment' => $this->fulfillment,
            'payment_mode' => $this->payment_mode,
            'payment_status' => $this->payment_status,
            'total' => $this->total,
            'note' => $this->note,
            'created_at' => $this->created_at?->toIso8601ZuluString(),
            'cancelled_by' => $this->cancelled_by,
            'cancel_reason' => $this->cancel_reason,
            // B6 : le salon ne voit plus la position une fois la commande terminée ou annulée ;
            // la cliente, elle, garde toujours la sienne.
            'delivery' => $this->fulfillment === 'delivery' && ($this->isOpen() || ! $this->forSalon) ? [
                'lat' => $this->delivery_lat,
                'lng' => $this->delivery_lng,
                'address' => $this->delivery_address,
            ] : null,
            'can_pay' => ! $this->forSalon && $this->canPay(),
            'can_cancel' => $this->forSalon ? $this->isOpen() : $this->canBeCancelledByClient(),
            'items' => $this->items->map(fn ($i) => [
                'product_id' => $i->product_id,
                'name' => $i->name,
                'unit_price' => $i->unit_price,
                'quantity' => $i->quantity,
                'photo' => Thumbs::url($i->product?->photo),
            ])->values(),
            'salon' => $this->whenLoaded('salon', fn () => [
                'slug' => $this->salon->slug,
                'name' => $this->salon->name,
                'phone' => $this->salon->phone,
                'address' => $this->salon->address,
                'cover' => Media::url($this->salon->cover),
            ]),
            'client' => $this->when($this->forSalon, fn () => [
                'id' => $this->user?->id,
                'name' => $this->user?->name,
                'phone' => $this->user?->phone,
            ]),
        ];
    }
}
