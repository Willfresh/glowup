<?php

namespace App\Models;

use App\Support\Geo;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

/** Ville du référentiel (CONCEPTION §13). Les salons y sont rattachés par leur nom. */
class City extends Model
{
    public $timestamps = false;

    protected $fillable = ['name', 'slug', 'region', 'latitude', 'longitude'];

    protected function casts(): array
    {
        return ['latitude' => 'float', 'longitude' => 'float'];
    }

    /** « lomé », « LOME », « Lomé » ou « lome » → Lomé (L4). */
    public static function resolve(?string $input): ?self
    {
        $slug = Str::slug((string) $input);

        return $slug === '' ? null : static::where('slug', $slug)->first();
    }

    /** Ville du référentiel la plus proche d'un point. */
    public static function nearest(float $lat, float $lng): ?self
    {
        return static::all()->sortBy(fn (self $c) => Geo::km($lat, $lng, $c->latitude, $c->longitude))->first();
    }
}
