<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Services\AccountService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    private const LOGIN_MAX_ATTEMPTS = 5;

    private const LOGIN_LOCK_SECONDS = 15 * 60;

    private const ADMIN_TOKEN_HOURS = 12;

    /** Empreinte bcrypt quelconque, comparée quand le compte n'existe pas. */
    private const DUMMY_HASH = '$2y$12$YCC3862iht4MaXqOkvqSYetk823z6jBe.D9DgGEdxJH65a3UTLpnK';

    public function register(Request $request): JsonResponse
    {
        $request->merge(['phone' => $this->normalizePhone($request->input('phone'))]);

        $data = $request->validate([
            'name' => ['required', 'string', 'max:120'],
            'email' => ['nullable', 'email', 'max:190', 'unique:users,email'],
            'phone' => ['nullable', 'required_without:email', 'regex:/^\+?[0-9]{8,15}$/', 'unique:users,phone'],
            'password' => ['required', 'string', 'min:8', 'max:120'],
            // Seuls les comptes client et professionnel sont ouverts à l'inscription.
            'account_type' => ['nullable', 'in:client,salon'],
            'device_name' => ['nullable', 'string', 'max:80'],
        ]);

        $user = new User([
            'name' => $data['name'],
            'email' => $data['email'] ?? null,
            'phone' => $data['phone'] ?? null,
            'password' => $data['password'],
        ]);
        $user->role = ($data['account_type'] ?? 'client') === 'salon' ? User::ROLE_SALON : User::ROLE_CLIENT;
        $user->save();

        return $this->tokenResponse($user, $data['device_name'] ?? 'app', 201);
    }

    public function login(Request $request): JsonResponse
    {
        $data = $request->validate([
            'login' => ['required', 'string', 'max:190'],
            'password' => ['required', 'string'],
            'device_name' => ['nullable', 'string', 'max:80'],
        ]);

        $login = trim($data['login']);
        $normalized = str_contains($login, '@') ? $login : (string) $this->normalizePhone($login);

        // X2 : 5 essais par compte et par quart d'heure, quelle que soit l'adresse IP.
        $attemptsKey = 'login:'.mb_strtolower($normalized);
        if (RateLimiter::tooManyAttempts($attemptsKey, self::LOGIN_MAX_ATTEMPTS)) {
            abort(429, 'Trop d\'essais. Réessayez dans '.max(1, (int) ceil(RateLimiter::availableIn($attemptsKey) / 60)).' min.');
        }

        $user = str_contains($login, '@')
            ? User::where('email', $normalized)->first()
            : User::where('phone', $normalized)->first();

        // X2 : même durée de calcul que le compte existe ou non (pas de tri des numéros inscrits au chronomètre).
        $passwordOk = Hash::check($data['password'], $user?->password ?? self::DUMMY_HASH);
        if (! $user || ! $passwordOk) {
            RateLimiter::hit($attemptsKey, self::LOGIN_LOCK_SECONDS);
            throw ValidationException::withMessages(['login' => 'Identifiants incorrects.']);
        }
        RateLimiter::clear($attemptsKey);

        abort_unless($user->isActive(), 403, 'Ce compte est suspendu.');

        return $this->tokenResponse($user, $data['device_name'] ?? 'app');
    }

    public function logout(Request $request): Response
    {
        $request->user()->currentAccessToken()->delete();

        return response()->noContent();
    }

    public function me(Request $request): UserResource
    {
        return new UserResource($request->user());
    }

    public function updateMe(Request $request): UserResource
    {
        $user = $request->user();
        if ($request->has('phone')) {
            $request->merge(['phone' => $this->normalizePhone($request->input('phone'))]);
        }
        if ($request->filled('payment_phone')) {
            // Numéro togolais à 8 chiffres → indicatif +228 (T-Money et Flooz sont des numéros du Togo).
            $phone = (string) $this->normalizePhone($request->input('payment_phone'));
            $request->merge(['payment_phone' => preg_match('/^[0-9]{8}$/', $phone) ? '+228'.$phone : $phone]);
        }
        if ($request->filled('name')) {
            $request->merge(['name' => trim((string) $request->input('name'))]);
        }

        $data = $request->validate([
            'name' => ['sometimes', 'string', 'min:2', 'max:120'],
            'email' => ['sometimes', 'nullable', 'email', 'max:190', 'unique:users,email,'.$user->id],
            'phone' => ['sometimes', 'nullable', 'regex:/^\+?[0-9]{8,15}$/', 'unique:users,phone,'.$user->id],
            'current_password' => ['nullable', 'string'],
            // Profil haut de gamme (§20)
            'notification_prefs' => ['sometimes', 'array'],
            'notification_prefs.*' => ['boolean'],
            'beauty_profile' => ['sometimes', 'array'],
            'beauty_profile.*' => ['nullable', 'string', 'max:280'],
            'share_beauty_profile' => ['sometimes', 'boolean'],
            'payment_provider' => ['sometimes', 'nullable', Rule::in(['tmoney', 'flooz'])],
            'payment_phone' => ['sometimes', 'nullable', 'regex:/^\+?[0-9]{8,15}$/'],
        ], ['phone.unique' => 'Ce numéro est déjà utilisé par un autre compte.', 'email.unique' => 'Cette adresse est déjà utilisée par un autre compte.']);

        // P1 : changer un identifiant de connexion demande le mot de passe actuel.
        $changesLogin = (array_key_exists('phone', $data) && $data['phone'] !== $user->phone)
            || (array_key_exists('email', $data) && $data['email'] !== $user->email);
        if ($changesLogin && ! Hash::check((string) ($data['current_password'] ?? ''), $user->password)) {
            throw ValidationException::withMessages(['current_password' => 'Mot de passe incorrect : il est demandé pour changer de téléphone ou d\'e-mail.']);
        }
        // P2 : il reste toujours un moyen de se connecter.
        $phone = array_key_exists('phone', $data) ? $data['phone'] : $user->phone;
        $email = array_key_exists('email', $data) ? $data['email'] : $user->email;
        if (! $phone && ! $email) {
            throw ValidationException::withMessages(['phone' => 'Gardez au moins un téléphone ou un e-mail pour vous connecter.']);
        }

        unset($data['current_password']);
        // Seules les catégories connues sont gardées, fusionnées avec l'existant.
        if (isset($data['notification_prefs'])) {
            $data['notification_prefs'] = array_merge(
                $user->notificationPrefs(),
                array_intersect_key($data['notification_prefs'], array_flip(User::NOTIFICATION_CATEGORIES)),
            );
        }
        if (isset($data['beauty_profile'])) {
            $merged = array_merge((array) ($user->beauty_profile ?? []), array_intersect_key($data['beauty_profile'], array_flip(User::BEAUTY_FIELDS)));
            $data['beauty_profile'] = array_filter(array_map(fn ($v) => is_string($v) ? trim($v) : $v, $merged), fn ($v) => $v !== null && $v !== '');
        }
        $user->update($data);

        return new UserResource($user);
    }

    /** Supprimer mon compte (CONCEPTION §17). */
    public function destroyMe(Request $request, AccountService $accounts): Response
    {
        $data = $request->validate(['password' => ['required', 'string']]);
        $accounts->delete($request->user(), $data['password']);

        return response()->noContent();
    }

    private function tokenResponse(User $user, string $device, int $status = 200): JsonResponse
    {
        return response()->json([
            'data' => [
                // X1 : un jeton administrateur ne vit que 12 h (comme le cookie de l'espace admin).
                'token' => $user->createToken($device, ['*'], $user->isAdmin() ? now()->addHours(self::ADMIN_TOKEN_HOURS) : null)->plainTextToken,
                'user' => new UserResource($user),
            ],
        ], $status);
    }

    /** « +228 90 00 00 01 » → « +22890000001 ». */
    private function normalizePhone(?string $phone): ?string
    {
        if ($phone === null || trim($phone) === '') {
            return null;
        }

        return preg_replace('/[\s.\-()]/', '', $phone);
    }
}
