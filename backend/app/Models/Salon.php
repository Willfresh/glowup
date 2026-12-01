<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * `status`, `rating_*` et `approved_at` ne sont pas assignables en masse :
 * seuls l'admin (validation) et le recalcul des avis les modifient.
 */
#[Fillable(['name', 'slug', 'type', 'description', 'phone', 'city', 'district', 'address',
    'latitude', 'longitude', 'cover', 'seats', 'away_message'])]
class Salon extends Model
{
    use HasFactory;

    public const TYPES = ['coiffure', 'institut', 'barbier', 'independant'];

    /** Réponses rapides proposées tant que le salon n'a pas écrit les siennes (CONCEPTION §20). */
    public const DEFAULT_QUICK_REPLIES = [
        "Bonjour ! Oui, c'est disponible.",
        "Vous pouvez réserver directement dans l'appli, le créneau est garanti.",
        'Pensez à apporter vos mèches.',
        'À quelle heure souhaitez-vous venir ?',
        'Merci, à bientôt au salon !',
    ];

    /** Message d'absence par défaut, quand le salon n'a pas écrit le sien. */
    public const DEFAULT_AWAY_MESSAGE = 'Merci pour votre message ! Le salon est fermé pour le moment : nous vous répondons dès la réouverture.';

    protected function casts(): array
    {
        return [
            'latitude' => 'float',
            'longitude' => 'float',
            'location_exact' => 'boolean',
            'rating_avg' => 'float',
            'approved_at' => 'datetime',
            'seats' => 'integer',
            'quick_replies' => 'array',
        ];
    }

    /**
     * Position du salon (CONCEPTION §13) :
     * - relevée sur place (coordonnées fournies) → `location_exact` ;
     * - sinon, ou si la ville change sans nouvelle position, le centre de sa ville :
     *   le salon reste trouvable « autour de moi », mais n'est pas montré sur une carte (L8).
     */
    protected static function booted(): void
    {
        static::saving(function (Salon $salon) {
            if ($salon->isDirty('latitude') && $salon->latitude !== null && $salon->longitude !== null) {
                $salon->location_exact = true;
            } elseif (($salon->latitude === null || $salon->isDirty('city'))
                && $city = City::where('name', $salon->city)->first()) {
                $salon->latitude = $city->latitude;
                $salon->longitude = $city->longitude;
                $salon->location_exact = false;
            }
        });
    }

    public function getRouteKeyName(): string
    {
        return 'slug';
    }

    /** Seuls les salons validés sont visibles du public (risque R4). */
    public function scopeVisible(Builder $q): Builder
    {
        return $q->where('status', 'approved');
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    public function services(): HasMany
    {
        return $this->hasMany(Service::class);
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function photos(): HasMany
    {
        return $this->hasMany(SalonPhoto::class)->orderBy('position');
    }

    public function openingHours(): HasMany
    {
        return $this->hasMany(OpeningHour::class)->orderBy('weekday');
    }

    public function closures(): HasMany
    {
        return $this->hasMany(SalonClosure::class);
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }
}
