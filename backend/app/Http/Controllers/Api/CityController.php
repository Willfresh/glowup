<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\City;
use App\Models\Salon;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class CityController extends Controller
{
    /**
     * Villes qui ont des salons visibles, les plus fournies d'abord.
     * `?all=1` : tout le référentiel (choix de la ville d'un salon).
     */
    public function index(Request $request): JsonResponse
    {
        $counts = Salon::visible()->selectRaw('city, count(*) as n')->groupBy('city')->pluck('n', 'city');

        $cities = City::orderBy('name')->get()
            ->map(fn (City $c) => [
                'name' => $c->name,
                'slug' => $c->slug,
                'region' => $c->region,
                'latitude' => $c->latitude,
                'longitude' => $c->longitude,
                'salons_count' => (int) ($counts[$c->name] ?? 0),
            ]);

        if (! $request->boolean('all')) {
            $cities = $cities->where('salons_count', '>', 0)->sortByDesc('salons_count');
        }

        return response()->json(['data' => $cities->values()]);
    }
}
