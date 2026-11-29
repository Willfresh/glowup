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
    'latitude', 'longitude', 'cover', 'seats'])]
class Salon extends Model
{
    use HasFactory;

    public const TYPES = ['coiffure', 'institut', 'barbier', 'independant'];

    protected function casts(): array
    {
        return [
            'latitude' => 'float',
            'longitude' => 'float',
            'rating_avg' => 'float',
            'approved_at' => 'datetime',
            'seats' => 'integer',
        ];
    }

    /**
     * Sans position précise, le salon prend le centre de sa ville : il reste
     * trouvable par la recherche « autour de moi » (CONCEPTION §13).
     */
    protected static function booted(): void
    {
        static::saving(function (Salon $salon) {
            if (($salon->latitude === null || $salon->isDirty('city')) && ! $salon->isDirty('latitude')
                && $city = City::where('name', $salon->city)->first()) {
                $salon->latitude = $city->latitude;
                $salon->longitude = $city->longitude;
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
