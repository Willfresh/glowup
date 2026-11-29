<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SalonDetailResource;
use App\Http\Resources\SalonResource;
use App\Models\City;
use App\Models\Salon;
use App\Services\SlotService;
use App\Support\Geo;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class SalonController extends Controller
{
    /** Paliers d'élargissement de la recherche « autour de moi » (L3). */
    private const RADII_KM = [10, 25, 50, 100, 200, 400];

    /** Recherche publique : ville, texte, catégorie, type, proximité. */
    public function index(Request $request): AnonymousResourceCollection
    {
        $data = $request->validate([
            'q' => ['nullable', 'string', 'max:80'],
            'city' => ['nullable', 'string', 'max:80'],
            'category' => ['nullable', 'string', 'max:80'],
            'type' => ['nullable', 'in:'.implode(',', Salon::TYPES)],
            'lat' => ['nullable', 'numeric', 'between:-90,90', 'required_with:lng'],
            'lng' => ['nullable', 'numeric', 'between:-180,180', 'required_with:lat'],
            'radius_km' => ['nullable', 'numeric', 'min:1', 'max:50'],
        ]);

        $query = Salon::query()->visible()
            // Slug ou nom, peu importe la casse et les accents (L4, L7).
            ->when($data['city'] ?? null, fn (Builder $q, $city) => $q->where('city', City::resolve($city)?->name ?? $city))
            ->when($data['type'] ?? null, fn (Builder $q, $type) => $q->where('type', $type))
            ->when($data['q'] ?? null, fn (Builder $q, $text) => $q->where(
                fn (Builder $q) => $q->where('name', 'like', "%{$text}%")
                    ->orWhere('district', 'like', "%{$text}%")
                    ->orWhereHas('services', fn (Builder $q) => $q->where('is_active', true)->where('name', 'like', "%{$text}%"))
            ))
            ->when($data['category'] ?? null, fn (Builder $q, $slug) => $q->whereHas(
                'services',
                fn (Builder $q) => $q->where('is_active', true)->whereHas('category', fn (Builder $q) => $q->where('slug', $slug))
            ))
            ->withMin(['services as price_from' => fn (Builder $q) => $q->where('is_active', true)], 'price');

        if (isset($data['lat'], $data['lng'])) {
            return $this->near($query, (float) $data['lat'], (float) $data['lng'], (float) ($data['radius_km'] ?? self::RADII_KM[0]));
        }

        return SalonResource::collection(
            $query->orderByDesc('rating_avg')->orderByDesc('rating_count')->paginate(20)->withQueryString()
        );
    }

    public function show(Salon $salon): SalonDetailResource
    {
        abort_unless($salon->status === 'approved', 404);

        $salon->load([
            'services' => fn ($q) => $q->where('is_active', true)->orderBy('price'),
            'services.category',
            'photos',
            'openingHours',
            'reviews' => fn ($q) => $q->where('status', 'visible')->latest()->limit(10),
            'reviews.user:id,name,photo',
        ]);

        return new SalonDetailResource($salon);
    }

    public function slots(Request $request, Salon $salon, SlotService $slots): JsonResponse
    {
        abort_unless($salon->status === 'approved', 404);

        $today = CarbonImmutable::now(config('glowup.timezone'))->toDateString();
        $last = CarbonImmutable::now(config('glowup.timezone'))->addDays((int) config('glowup.max_days_ahead'))->toDateString();

        $data = $request->validate([
            'service_id' => ['required', 'integer'],
            'date' => ['required', 'date_format:Y-m-d', "after_or_equal:{$today}", "before_or_equal:{$last}"],
        ]);

        $service = $salon->services()->where('is_active', true)->findOrFail($data['service_id']);

        return response()->json(['data' => [
            'date' => $data['date'],
            'service_id' => $service->id,
            'duration_min' => $service->duration_min,
            'slots' => $slots->forDate($salon, $service, $data['date']),
        ]]);
    }

    /**
     * Proximité : pré-filtre SQL par carré englobant (indexé), puis distance
     * exacte en PHP — portable SQLite / MySQL. Sans résultat, le rayon s'élargit
     * par paliers (L3). La position n'est jamais enregistrée (L1).
     */
    private function near(Builder $query, float $lat, float $lng, float $radiusKm): AnonymousResourceCollection
    {
        $radii = [$radiusKm, ...array_filter(self::RADII_KM, fn ($r) => $r > $radiusKm)];
        foreach ($radii as $radius) {
            $salons = $this->within(clone $query, $lat, $lng, $radius);
            if ($salons->isNotEmpty()) {
                break;
            }
        }
        $city = City::nearest($lat, $lng);

        return SalonResource::collection($salons)->additional(['meta' => [
            'radius_km' => $radius == (int) $radius ? (int) $radius : $radius,
            'expanded' => $radius > $radiusKm,
            'city' => $city ? ['name' => $city->name, 'slug' => $city->slug] : null,
        ]]);
    }

    private function within(Builder $query, float $lat, float $lng, float $radiusKm)
    {
        $dLat = rad2deg($radiusKm / Geo::EARTH_KM);
        $dLng = rad2deg($radiusKm / Geo::EARTH_KM / max(cos(deg2rad($lat)), 0.01));

        return $query
            ->whereBetween('latitude', [$lat - $dLat, $lat + $dLat])
            ->whereBetween('longitude', [$lng - $dLng, $lng + $dLng])
            ->limit(200)
            ->get()
            ->each(fn (Salon $s) => $s->distance_km = Geo::km($lat, $lng, $s->latitude, $s->longitude))
            ->filter(fn (Salon $s) => $s->distance_km <= $radiusKm)
            ->sortBy('distance_km')
            ->take(50)
            ->values();
    }
}
