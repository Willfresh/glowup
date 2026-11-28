<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;

/** Horaires en heure locale du salon (config glowup.timezone), weekday ISO 1..7. */
#[Fillable(['weekday', 'opens_at', 'closes_at'])]
class OpeningHour extends Model
{
    public $timestamps = false;

    protected function casts(): array
    {
        return ['weekday' => 'integer'];
    }
}
