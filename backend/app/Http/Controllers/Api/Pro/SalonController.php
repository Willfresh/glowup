<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProSalonResource;
use App\Models\City;
use App\Models\Salon;
use App\Support\Geo;
use App\Support\Media;
use App\Support\Phone;
use App\Support\Thumbs;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class SalonController extends ProController
{
    private const WITH = ['photos', 'openingHours', 'closures', 'services'];

    /** Rectangle englobant le Togo, avec une marge d'une dizaine de km. */
    private const TOGO = ['lat' => [6.0, 11.2], 'lng' => [-0.2, 1.9]];

    /** Distance maximale entre la position relevée et le centre de la ville choisie. */
    private const MAX_KM_FROM_CITY = 50;

    /** Mon salon, ou `null` si le compte n'en a pas encore. */
    public function show(Request $request): JsonResponse|ProSalonResource
    {
        $salon = $request->user()->salon;

        return $salon
            ? new ProSalonResource($salon->load(self::WITH))
            : response()->json(['data' => null]);
    }

    public function store(Request $request): JsonResponse
    {
        abort_if($request->user()->salon()->exists(), 409, 'Votre compte a déjà un salon.');

        $data = $this->validated($request, creating: true);
        $this->checkPosition($data, null);
        $salon = new Salon($data);
        $salon->user_id = $request->user()->id;
        $salon->slug = $this->uniqueSlug($data['name']);
        $salon->status = 'pending'; // R4 : invisible jusqu'à validation admin
        $salon->save();

        return (new ProSalonResource($salon->load(self::WITH)))->response()->setStatusCode(201);
    }

    public function update(Request $request): ProSalonResource
    {
        $salon = $this->salon($request);
        $data = $this->validated($request, creating: false);
        $this->checkPosition($data, $salon);
        $salon->fill($data);

        // Un salon refusé repasse en revue après correction.
        if ($salon->status === 'rejected' && $salon->isDirty(array_diff(array_keys($data), ['away_message']))) {
            $salon->status = 'pending';
        }
        $salon->save();

        return new ProSalonResource($salon->load(self::WITH));
    }

    public function cover(Request $request): JsonResponse
    {
        $salon = $this->salon($request);
        $path = $this->storeImage($request, $salon);

        if ($salon->cover && ! str_starts_with($salon->cover, 'http')) {
            Storage::disk('public')->delete([$salon->cover, Thumbs::pathFor($salon->cover)]);
        }
        $salon->cover = $path;
        $salon->save();

        return response()->json(['data' => ['cover' => Media::url($path)]]);
    }

    public function addPhoto(Request $request): JsonResponse
    {
        $salon = $this->salon($request);
        abort_if($salon->photos()->count() >= 12, 422, '12 photos maximum.');

        $photo = $salon->photos()->create([
            'path' => $this->storeImage($request, $salon),
            'position' => (int) $salon->photos()->max('position') + 1,
        ]);

        return response()->json(['data' => ['id' => $photo->id, 'url' => Media::url($photo->path)]], 201);
    }

    public function deletePhoto(Request $request, int $photo): Response
    {
        $item = $this->salon($request)->photos()->findOrFail($photo);
        if (! str_starts_with($item->path, 'http')) {
            Storage::disk('public')->delete([$item->path, Thumbs::pathFor($item->path)]);
        }
        $item->delete();

        return response()->noContent();
    }

    private function validated(Request $request, bool $creating): array
    {
        if ($request->has('phone')) {
            $request->merge(['phone' => Phone::normalize($request->input('phone'))]);
        }
        // Ville ramenée à son nom officiel du référentiel (« lome » → « Lomé ») (L4).
        if ($request->filled('city') && $city = City::resolve($request->input('city'))) {
            $request->merge(['city' => $city->name]);
        }
        $req = $creating ? 'required' : 'sometimes';

        // `status`, `slug`, `rating_*` ne sont jamais lus ici (S2).
        return $request->validate([
            'name' => [$req, 'string', 'min:2', 'max:120'],
            'type' => [$req, Rule::in(Salon::TYPES)],
            'city' => [$req, 'string', 'max:80', Rule::exists('cities', 'name')],
            'description' => ['sometimes', 'nullable', 'string', 'max:2000'],
            'phone' => ['sometimes', 'nullable', 'regex:/^\+?[0-9]{8,15}$/'],
            'district' => ['sometimes', 'nullable', 'string', 'max:80'],
            'address' => ['sometimes', 'nullable', 'string', 'max:255'],
            // Togo et ses abords immédiats (L9) ; les deux ensemble, ou aucune.
            'latitude' => ['nullable', 'required_with:longitude', 'numeric', 'between:'.self::TOGO['lat'][0].','.self::TOGO['lat'][1]],
            'longitude' => ['nullable', 'required_with:latitude', 'numeric', 'between:'.self::TOGO['lng'][0].','.self::TOGO['lng'][1]],
            'seats' => ['sometimes', 'integer', 'min:1', 'max:30'],
            // Message d'absence automatique (§20, H5) ; vide = texte par défaut.
            'away_message' => ['sometimes', 'nullable', 'string', 'max:280'],
        ]);
    }

    /**
     * L9 : une position relevée loin de la ville choisie vient presque toujours
     * d'une pro qui n'était pas dans son salon. On refuse plutôt que d'égarer les clientes.
     */
    private function checkPosition(array $data, ?Salon $salon): void
    {
        if (! isset($data['latitude'], $data['longitude'])) {
            return;
        }
        $cityName = $data['city'] ?? $salon?->city;
        $city = $cityName ? City::where('name', $cityName)->first() : null;
        if (! $city) {
            return;
        }
        $km = Geo::km((float) $data['latitude'], (float) $data['longitude'], $city->latitude, $city->longitude);
        if ($km > self::MAX_KM_FROM_CITY) {
            throw ValidationException::withMessages([
                'latitude' => 'Cette position est à '.round($km)." km de {$city->name}. Relevez-la depuis le salon, ou corrigez la ville.",
            ]);
        }
    }

    /** S8 : images seulement, 5 Mo max, nom de fichier généré. */
    private function storeImage(Request $request, Salon $salon): string
    {
        $request->validate(['image' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120']]);
        /** @var UploadedFile $file */
        $file = $request->file('image');

        $path = $file->storeAs(
            'salons/'.$salon->id,
            Str::random(32).'.'.($file->guessExtension() ?? 'jpg'),
            'public',
        );
        Thumbs::make($path);

        return $path;
    }

    private function uniqueSlug(string $name): string
    {
        $base = Str::slug($name) ?: 'salon';
        $slug = $base;
        for ($i = 2; Salon::where('slug', $slug)->exists(); $i++) {
            $slug = $base.'-'.$i;
        }

        return $slug;
    }
}
