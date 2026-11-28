<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;

/** Aucun champ assignable en masse : tout est fixé par le service de réservation. */
class Booking extends Model
{
    use HasFactory;

    protected $guarded = ['*'];

    protected function casts(): array
    {
        return [
            'starts_at' => 'datetime',
            'ends_at' => 'datetime',
            'expires_at' => 'datetime',
            'cancelled_at' => 'datetime',
            'price' => 'integer',
        ];
    }

    /**
     * Réservations qui occupent un poste : confirmées / terminées, ou en
     * attente de paiement dont le blocage n'a pas expiré (risque R2).
     */
    public function scopeOccupying(Builder $q): Builder
    {
        return $q->where(function (Builder $q) {
            $q->whereIn('status', ['confirmed', 'completed'])
                ->orWhere(fn (Builder $q) => $q->where('status', 'pending_payment')
                    ->where('expires_at', '>', now()));
        });
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function salon(): BelongsTo
    {
        return $this->belongsTo(Salon::class);
    }

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }

    public function payments(): HasMany
    {
        return $this->hasMany(Payment::class);
    }

    public function review(): HasOne
    {
        return $this->hasOne(Review::class);
    }
}
