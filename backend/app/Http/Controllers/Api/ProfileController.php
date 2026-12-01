<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\UserAddress;
use App\Support\Thumbs;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\Rules\Password;
use Illuminate\Validation\ValidationException;

/** Profil haut de gamme (CONCEPTION §20) : photo, mot de passe, adresses, contacts du support. */
class ProfileController extends Controller
{
    public function photo(Request $request): UserResource
    {
        $request->validate(['image' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120']]);
        /** @var UploadedFile $file */
        $file = $request->file('image');
        $user = $request->user();

        $path = $file->storeAs('users/'.$user->id, Str::random(32).'.'.($file->guessExtension() ?? 'jpg'), 'public');
        Thumbs::make($path);
        $this->forgetPhoto($user->photo);
        $user->forceFill(['photo' => $path])->save();

        return new UserResource($user);
    }

    private function forgetPhoto(?string $path): void
    {
        if ($path && ! str_starts_with($path, 'http')) {
            Storage::disk('public')->delete([$path, Thumbs::pathFor($path)]);
        }
    }

    public function removePhoto(Request $request): UserResource
    {
        $user = $request->user();
        $this->forgetPhoto($user->photo);
        $user->forceFill(['photo' => null])->save();

        return new UserResource($user);
    }

    /** H8 : mot de passe actuel exigé ; les autres appareils sont déconnectés. */
    public function password(Request $request): Response
    {
        $data = $request->validate([
            'current_password' => ['required', 'string'],
            'password' => ['required', 'string', 'confirmed', Password::min(8)],
        ]);
        $user = $request->user();
        if (! Hash::check($data['current_password'], $user->password)) {
            throw ValidationException::withMessages(['current_password' => 'Mot de passe actuel incorrect.']);
        }
        $user->forceFill(['password' => $data['password']])->save();
        $current = $user->currentAccessToken();
        $user->tokens()->when($current && isset($current->id), fn ($q) => $q->whereKeyNot($current->id))->delete();

        return response()->noContent();
    }

    // ---------- Adresses de livraison (H10) ----------

    public function addresses(Request $request): JsonResponse
    {
        return response()->json(['data' => $request->user()->addresses()->latest('id')->get()->map->toRow()->values()]);
    }

    public function storeAddress(Request $request): JsonResponse
    {
        $user = $request->user();
        if ($user->addresses()->count() >= UserAddress::MAX) {
            throw ValidationException::withMessages(['address' => 'Dix adresses au plus : supprimez-en une pour en ajouter une autre.']);
        }
        $address = $user->addresses()->create($this->validatedAddress($request, creating: true));

        return response()->json(['data' => $address->toRow()], 201);
    }

    public function updateAddress(Request $request, int $address): JsonResponse
    {
        $item = $request->user()->addresses()->findOrFail($address);
        $item->update($this->validatedAddress($request, creating: false));

        return response()->json(['data' => $item->toRow()]);
    }

    public function destroyAddress(Request $request, int $address): Response
    {
        $request->user()->addresses()->findOrFail($address)->delete();

        return response()->noContent();
    }

    /** @return array<string, mixed> */
    private function validatedAddress(Request $request, bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';
        foreach (['label', 'address'] as $field) {
            if ($request->has($field)) {
                $request->merge([$field => trim((string) $request->input($field))]);
            }
        }

        return $request->validate([
            'label' => [$req, 'string', 'min:2', 'max:40'],
            // Même règle que la livraison d'une commande (B10) : assez précise pour être trouvée.
            'address' => [$req, 'string', 'min:10', 'max:255'],
            'lat' => ['nullable', 'required_with:lng', 'numeric', 'between:-90,90'],
            'lng' => ['nullable', 'required_with:lat', 'numeric', 'between:-180,180'],
        ]);
    }

    /** Contacts de l'équipe GlowUp (aide). Vides tant qu'ils ne sont pas configurés. */
    public function appConfig(): JsonResponse
    {
        $whatsapp = config('glowup.support_whatsapp');

        return response()->json(['data' => [
            'support_whatsapp' => $whatsapp ? ltrim((string) $whatsapp, '+') : null,
            'support_email' => config('glowup.support_email') ?: null,
        ]]);
    }
}
