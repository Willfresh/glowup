<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin \App\Models\Payment */
class PaymentResource extends JsonResource
{
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'status' => $this->status,
            'amount' => $this->amount,
            'method' => $this->payload['method'] ?? null,
            'provider' => $this->provider,
            'provider_ref' => $this->provider_ref,
            'instructions' => $this->payload['instructions'] ?? null,
            'redirect_url' => $this->payload['redirect_url'] ?? null,
            // L'app propose un bouton « simuler » uniquement en démo.
            'is_demo' => $this->provider === 'fake',
        ];
    }
}
