<?php

namespace App\Models;

use Database\Factories\UserAddressFactory;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/** Adresse de livraison enregistrée (CONCEPTION §20, H10 : 10 au plus). */
class UserAddress extends Model
{
    /** @use HasFactory<UserAddressFactory> */
    use HasFactory;

    public const MAX = 10;

    protected $fillable = ['label', 'address', 'lat', 'lng'];

    protected function casts(): array
    {
        return ['lat' => 'float', 'lng' => 'float'];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    /** @return array<string, mixed> */
    public function toRow(): array
    {
        return ['id' => $this->id, 'label' => $this->label, 'address' => $this->address, 'lat' => $this->lat, 'lng' => $this->lng];
    }
}
