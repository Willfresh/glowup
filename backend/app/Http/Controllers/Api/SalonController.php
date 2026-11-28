<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SalonDetailResource;
use App\Http\Resources\SalonResource;
use App\Models\Salon;
use App\Services\SlotService;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class SalonController extends Controller
{
    private const EARTH_KM = 6371;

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
            ->when($data['city'] ?? null, fn (Builder $q, $city) => $q->where('city', $city))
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
            return SalonResource::collection($this->near($query, (float) $data['lat'], (float) $data['lng'], (float) ($data['radius_km'] ?? 10)));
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
     * exacte (haversine) en PHP — portable SQLite / MySQL.
     */
    private function near(Builder $query, float $lat, float $lng, float $radiusKm)
    {
        $dLat = rad2deg($radiusKm / self::EARTH_KM);
        $dLng = rad2deg($radiusKm / self::EARTH_KM / max(cos(deg2rad($lat)), 0.01));

        return $query
            ->whereBetween('latitude', [$lat - $dLat, $lat + $dLat])
            ->whereBetween('longitude', [$lng - $dLng, $lng + $dLng])
            ->limit(200)
            ->get()
            ->each(fn (Salon $s) => $s->distance_km = $this->haversine($lat, $lng, $s->latitude, $s->longitude))
            ->filter(fn (Salon $s) => $s->distance_km <= $radiusKm)
            ->sortBy('distance_km')
            ->take(50)
            ->values();
    }

    private function haversine(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return round(self::EARTH_KM * 2 * atan2(sqrt($a), sqrt(1 - $a)), 2);
    }
}
