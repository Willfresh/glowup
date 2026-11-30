<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Payment extends Model
{
    protected $guarded = ['*'];

    protected function casts(): array
    {
        return [
            'payload' => 'array',
            'paid_at' => 'datetime',
            'amount' => 'integer',
        ];
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    /** Référence de ce qui est payé : RDV (GU…) ou commande (GC…). */
    public function reference(): string
    {
        return (string) ($this->order_id !== null ? $this->order?->reference : $this->booking?->reference);
    }

    /** Un paiement concerne un RDV ou une commande de la boutique (CONCEPTION §18). */
    public function order(): BelongsTo
    {
        return $this->belongsTo(Order::class);
    }
}
