<?php

namespace App\Payments;

use App\Models\Payment;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

/**
 * Passerelle de développement : aucune transaction réelle. Les notifications
 * doivent être signées (HMAC-SHA256 du corps avec FAKE_GATEWAY_SECRET), comme
 * avec un vrai prestataire, pour exercer les mêmes contrôles.
 */
class FakeGateway implements PaymentGateway
{
    public function initiate(Payment $payment, string $method, ?string $phone): array
    {
        return [
            'provider_ref' => 'FAKE-'.Str::upper(Str::random(12)),
            'instructions' => match ($method) {
                'card' => 'Mode démo : paiement par carte simulé.',
                default => 'Mode démo : validez le paiement de '.number_format($payment->amount, 0, ',', ' ').' FCFA sur votre téléphone.',
            },
            'redirect_url' => null,
        ];
    }

    public function verifyWebhook(Request $request): ?array
    {
        $signature = (string) $request->header('X-Glowup-Signature');
        $expected = hash_hmac('sha256', $request->getContent(), (string) config('glowup.fake_gateway_secret'));

        if ($signature === '' || ! hash_equals($expected, $signature)) {
            return null;
        }

        return [
            'provider_ref' => (string) $request->input('provider_ref'),
            'status' => in_array($request->input('status'), ['succeeded', 'failed'], true) ? $request->input('status') : 'pending',
            'amount' => (int) $request->input('amount'),
        ];
    }
}
