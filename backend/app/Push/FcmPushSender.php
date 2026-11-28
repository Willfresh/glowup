<?php

namespace App\Push;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * Firebase Cloud Messaging, API HTTP v1.
 *
 * Authentification par compte de service : JWT signé (RS256) échangé contre
 * un jeton d'accès Google, mis en cache 50 minutes.
 * NON TESTÉ contre Firebase : nécessite le projet et sa clé (voir config/glowup.php).
 */
class FcmPushSender implements PushSender
{
    public function send(array $tokens, array $message): array
    {
        $project = config('glowup.fcm.project_id');
        $invalid = [];

        foreach ($tokens as $token) {
            $res = Http::withToken($this->accessToken())
                ->timeout(10)
                ->post("https://fcm.googleapis.com/v1/projects/{$project}/messages:send", [
                    'message' => [
                        'token' => $token,
                        'notification' => ['title' => $message['title'], 'body' => $message['body']],
                        'data' => array_map('strval', $message['data'] ?? []),
                        'android' => ['priority' => 'high', 'notification' => ['channel_id' => 'glowup']],
                    ],
                ]);

            if ($res->successful()) {
                continue;
            }
            // Appareil désinstallé ou jeton expiré : on l'oubliera.
            $status = $res->json('error.details.0.errorCode') ?? $res->json('error.status');
            if (in_array($status, ['UNREGISTERED', 'INVALID_ARGUMENT', 'NOT_FOUND'], true)) {
                $invalid[] = $token;
            } else {
                Log::warning('[push] échec FCM', ['status' => $res->status(), 'error' => $res->json('error.message')]);
            }
        }

        return $invalid;
    }

    private function accessToken(): string
    {
        return Cache::remember('fcm.access_token', now()->addMinutes(50), function () {
            $path = config('glowup.fcm.credentials');
            $key = $path && is_readable($path) ? json_decode((string) file_get_contents($path), true) : null;
            if (! $key || empty($key['private_key']) || empty($key['client_email'])) {
                throw new RuntimeException('Clé du compte de service Firebase introuvable (FCM_CREDENTIALS).');
            }

            $b64 = fn (string $s) => rtrim(strtr(base64_encode($s), '+/', '-_'), '=');
            $now = time();
            $unsigned = $b64(json_encode(['alg' => 'RS256', 'typ' => 'JWT'])).'.'.$b64(json_encode([
                'iss' => $key['client_email'],
                'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                'aud' => 'https://oauth2.googleapis.com/token',
                'iat' => $now,
                'exp' => $now + 3600,
            ]));
            openssl_sign($unsigned, $signature, $key['private_key'], OPENSSL_ALGO_SHA256);

            return Http::asForm()->post('https://oauth2.googleapis.com/token', [
                'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                'assertion' => $unsigned.'.'.$b64($signature),
            ])->throw()->json('access_token');
        });
    }
}
