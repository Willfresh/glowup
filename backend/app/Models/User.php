<?php

namespace App\Models;

use Database\Factories\UserFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Attributes\Hidden;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;
use Laravel\Sanctum\HasApiTokens;

/**
 * `role` et `status` ne sont volontairement PAS assignables en masse :
 * on les fixe explicitement (sinon un client pourrait s'inscrire « admin »).
 */
#[Fillable(['name', 'email', 'phone', 'password', 'photo'])]
#[Hidden(['password', 'remember_token'])]
class User extends Authenticatable
{
    /** @use HasFactory<UserFactory> */
    use HasApiTokens, HasFactory, Notifiable;

    /** Nom affiché à la place d'un compte supprimé (avis, historique du salon). */
    public const DELETED_NAME = 'Ancienne cliente';

    public const DELETED_SALON_NAME = 'Ancien compte salon';

    public const ROLE_CLIENT = 'client';

    public const ROLE_SALON = 'salon';

    public const ROLE_ADMIN = 'admin';

    /** Valeurs par défaut (identiques à la base) : un modèle neuf est un client actif. */
    protected $attributes = [
        'role' => self::ROLE_CLIENT,
        'status' => 'active',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
        ];
    }

    public function isAdmin(): bool
    {
        return $this->role === self::ROLE_ADMIN;
    }

    public function isSalon(): bool
    {
        return $this->role === self::ROLE_SALON;
    }

    public function isActive(): bool
    {
        return $this->status === 'active';
    }

    public function salon(): HasOne
    {
        return $this->hasOne(Salon::class);
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class);
    }

    public function orders(): HasMany
    {
        return $this->hasMany(Order::class);
    }

    public function deviceTokens(): HasMany
    {
        return $this->hasMany(DeviceToken::class);
    }

    public function favorites(): BelongsToMany
    {
        return $this->belongsToMany(Salon::class, 'favorites')->withTimestamps();
    }
}
