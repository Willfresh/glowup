<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SalonDetailResource;
use App\Http\Resources\SalonResource;
use App\Models\Booking;
use App\Models\City;
use App\Models\Salon;
use App\Models\Service;
use App\Services\SlotService;
use App\Support\Geo;
use Carbon\CarbonImmutable;
use Closure;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Relations\HasMany;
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
            'max_price' => ['nullable', 'integer', 'min:0'],
            'open_now' => ['nullable', 'boolean'],
            'available' => ['nullable', 'in:today,tomorrow'],
        ]);
        $now = CarbonImmutable::now(config('glowup.timezone'));

        $query = Salon::query()->visible()
            // Slug ou nom, peu importe la casse et les accents (L4, L7).
            ->when($data['city'] ?? null, fn (Builder $q, $city) => $q->where('city', City::resolve($city)?->name ?? $city))
            ->when($data['type'] ?? null, fn (Builder $q, $type) => $q->where('type', $type))
            ->when($data['q'] ?? null, fn (Builder $q, $text) => $q->where(
                fn (Builder $q) => $q->where('name', 'like', "%{$text}%")
                    ->orWhere('district', 'like', "%{$text}%")
                    ->orWhereHas('services', fn (Builder $q) => $q->where('is_active', true)->where('name', 'like', "%{$text}%"))
            ))
            // F2 : catégorie et prix s'appliquent à la même prestation.
            ->when(isset($data['category']) || isset($data['max_price']), fn (Builder $q) => $q->whereHas(
                'services',
                fn (Builder $q) => $this->matchingServices($q, $data)
            ))
            ->when($request->boolean('open_now'), fn (Builder $q) => $q
                ->whereHas('openingHours', fn (Builder $q) => $q->where('weekday', $now->dayOfWeekIso)
                    ->where('opens_at', '<=', $now->format('H:i:s'))
                    ->where('closes_at', '>', $now->format('H:i:s')))
                ->whereDoesntHave('closures', fn (Builder $q) => $q->where('date', $now->toDateString())))
            ->withMin(['services as price_from' => fn (Builder $q) => $q->where('is_active', true)], 'price');

        // F1 : « disponible aujourd'hui / demain » = au moins un créneau libre pour une
        // prestation qui correspond aux filtres. Calculé après la requête (créneaux).
        $keep = null;
        if (isset($data['available'])) {
            $date = ($data['available'] === 'today' ? $now : $now->addDay())->toDateString();
            $keep = fn (Salon $salon) => $this->hasFreeSlot($salon, $date, $data);
        }

        if (isset($data['lat'], $data['lng'])) {
            return $this->near($query, (float) $data['lat'], (float) $data['lng'], (float) ($data['radius_km'] ?? self::RADII_KM[0]), $keep);
        }

        $query->orderByDesc('rating_avg')->orderByDesc('rating_count');
        if ($keep) {
            // F4 : on borne le calcul ; pas de pagination pour ce filtre.
            return SalonResource::collection($query->limit(100)->get()->filter($keep)->take(20)->values());
        }

        return SalonResource::collection($query->paginate(20)->withQueryString());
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
        ])->loadCount(['products' => fn ($q) => $q->where('is_active', true)]);

        return new SalonDetailResource($salon);
    }

    /**
     * Prochains créneaux libres, pour la prestation la plus courte (la fiche
     * salon les montre sans demander de choisir d'abord). Cherche sur 14 jours.
     */
    public function nextSlots(Request $request, Salon $salon, SlotService $slots): JsonResponse
    {
        abort_unless($salon->status === 'approved', 404);

        // Prestation demandée (ex. « Reprendre ce rendez-vous »), sinon la plus courte.
        $active = $salon->services()->where('is_active', true);
        $service = ($request->integer('service_id') ? (clone $active)->find($request->integer('service_id')) : null)
            ?? $active->orderBy('duration_min')->orderBy('price')->first();
        if (! $service) {
            return response()->json(['data' => null]);
        }
        $day = CarbonImmutable::now(config('glowup.timezone'));
        for ($i = 0; $i < 14; $i++, $day = $day->addDay()) {
            $free = $this->withoutClientClashes($slots->forDate($salon, $service, $day->toDateString()), $service);
            if ($free) {
                break;
            }
        }

        return response()->json(['data' => [
            'service' => ['id' => $service->id, 'name' => $service->name, 'duration_min' => $service->duration_min, 'price' => $service->price],
            'date' => $free ? $day->toDateString() : null,
            'slots' => array_slice($free, 0, 4),
        ]]);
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
            'slots' => $this->withoutClientClashes($slots->forDate($salon, $service, $data['date']), $service),
        ]]);
    }

    /**
     * Proximité : pré-filtre SQL par carré englobant (indexé), puis distance
     * exacte en PHP — portable SQLite / MySQL. Sans résultat, le rayon s'élargit
     * par paliers (L3). La position n'est jamais enregistrée (L1).
     */
    private function near(Builder $query, float $lat, float $lng, float $radiusKm, ?Closure $keep = null): AnonymousResourceCollection
    {
        $radii = [$radiusKm, ...array_filter(self::RADII_KM, fn ($r) => $r > $radiusKm)];
        foreach ($radii as $radius) {
            $salons = $this->within(clone $query, $lat, $lng, $radius);
            if ($keep) {
                $salons = $salons->filter($keep)->values();
            }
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

    /**
     * R9 : une cliente connectée ne voit pas les créneaux où elle a déjà un
     * rendez-vous (dans ce salon ou ailleurs) : elle ne pourrait pas les réserver.
     *
     * @param  list<array{time: string, starts_at: string}>  $free
     * @return list<array{time: string, starts_at: string}>
     */
    private function withoutClientClashes(array $free, Service $service): array
    {
        $user = auth('sanctum')->user();
        if (! $user || $free === []) {
            return $free;
        }
        $first = CarbonImmutable::parse($free[0]['starts_at']);
        $busy = Booking::where('user_id', $user->id)->occupying()
            ->where('ends_at', '>', $first)->where('starts_at', '<', $first->addDay())
            ->get(['starts_at', 'ends_at']);
        if ($busy->isEmpty()) {
            return $free;
        }

        return array_values(array_filter($free, function (array $slot) use ($busy, $service) {
            $start = CarbonImmutable::parse($slot['starts_at']);
            $end = $start->addMinutes($service->duration_min);

            return ! $busy->contains(fn ($b) => $b->starts_at < $end && $b->ends_at > $start);
        }));
    }

    /** Prestations actives qui correspondent aux filtres catégorie et prix. */
    private function matchingServices(Builder|HasMany $q, array $data): Builder|HasMany
    {
        return $q->where('is_active', true)
            ->when($data['category'] ?? null, fn ($q, $slug) => $q->whereHas('category', fn (Builder $q) => $q->where('slug', $slug)))
            ->when(isset($data['max_price']), fn ($q) => $q->where('price', '<=', (int) $data['max_price']));
    }

    private function hasFreeSlot(Salon $salon, string $date, array $data): bool
    {
        $service = $this->matchingServices($salon->services(), $data)->orderBy('duration_min')->first();

        return $service !== null && app(SlotService::class)->forDate($salon, $service, $date) !== [];
    }
}
