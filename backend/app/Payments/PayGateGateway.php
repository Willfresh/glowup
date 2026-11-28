<?php

namespace App\Payments;

use App\Models\Payment;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use RuntimeException;

/**
 * T-Money / Flooz via PayGate Global (Togo).
 *
 * ⚠ À valider avec la documentation officielle et un compte marchand avant la
 * mise en production (noms de champs, codes de statut) : non testé en réel.
 *
 * PayGate ne signe pas ses notifications : on ne fait JAMAIS confiance au
 * corps reçu. On en extrait seulement notre identifiant, puis on redemande le
 * statut à PayGate (serveur à serveur) — c'est ce contre-appel qui fait foi (R3).
 */
class PayGateGateway implements PaymentGateway
{
    public function initiate(Payment $payment, string $method, ?string $phone): array
    {
        $res = Http::asJson()->timeout(20)->post($this->url('/pay'), [
            'auth_token' => $this->token(),
            'phone_number' => $phone,
            'amount' => $payment->amount,
            'description' => 'GlowUp '.$payment->booking->reference,
            'identifier' => $this->identifier($payment),
            'network' => $method === 'flooz' ? 'FLOOZ' : 'TMONEY',
        ]);

        if (! $res->successful() || (int) $res->json('status') !== 0) {
            Log::warning('PayGate: initiation refusée', ['payment' => $payment->id, 'body' => $res->json()]);
            throw new RuntimeException('Le paiement mobile n\'a pas pu être lancé. Réessayez dans un instant.');
        }

        return [
            'provider_ref' => $this->identifier($payment),
            'instructions' => 'Validez le paiement sur votre téléphone ('.($method === 'flooz' ? 'Flooz' : 'T-Money').').',
            'redirect_url' => null,
        ];
    }

    public function verifyWebhook(Request $request): ?array
    {
        $identifier = (string) $request->input('identifier');
        if ($identifier === '') {
            return null;
        }

        $res = Http::asJson()->timeout(20)->post($this->url('/status'), [
            'auth_token' => $this->token(),
            'identifier' => $identifier,
        ]);
        if (! $res->successful()) {
            return null;
        }

        $status = match ((int) $res->json('status')) {
            0 => 'succeeded',
            2 => 'pending',
            default => 'failed',
        };

        return ['provider_ref' => $identifier, 'status' => $status, 'amount' => (int) $res->json('amount', $request->input('amount'))];
    }

    private function identifier(Payment $payment): string
    {
        return 'GLOWUP-'.$payment->id.'-'.$payment->booking->reference;
    }

    private function url(string $path): string
    {
        return rtrim((string) config('glowup.paygate.base_url'), '/').$path;
    }

    private function token(): string
    {
        return (string) config('glowup.paygate.auth_token') ?: throw new RuntimeException('PAYGATE_AUTH_TOKEN manquant.');
    }
}
