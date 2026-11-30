<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/** Commande d'articles à un salon. Aucun champ assignable en masse : tout passe par OrderService. */
class Order extends Model
{
    protected $guarded = ['*'];

    /** Statuts où la commande est encore en cours. */
    public const OPEN = ['pending', 'confirmed', 'ready'];

    protected function casts(): array
    {
        return [
            'total' => 'integer',
            'delivery_lat' => 'float',
            'delivery_lng' => 'float',
            'cancelled_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function salon(): BelongsTo
    {
        return $this->belongsTo(Salon::class);
    }

    public function items(): HasMany
    {
        return $this->hasMany(OrderItem::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }

    public function isOpen(): bool
    {
        return in_array($this->status, self::OPEN, true);
    }

    /** B4 : paiement en ligne seulement une fois la commande confirmée par le salon. */
    public function canPay(): bool
    {
        return $this->payment_mode === 'online' && $this->payment_status === 'unpaid'
            && in_array($this->status, ['confirmed', 'ready'], true);
    }

    /** B5 : la cliente annule tant que rien n'est payé ni remis. */
    public function canBeCancelledByClient(): bool
    {
        return in_array($this->status, ['pending', 'confirmed'], true) && $this->payment_status !== 'paid';
    }
}
