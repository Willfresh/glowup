<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Payment;
use App\Payments\PaymentManager;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Log;

/** Notifications des prestataires de paiement (risque R3). */
class PaymentWebhookController extends Controller
{
    public function __invoke(Request $request, string $provider, PaymentManager $payments): JsonResponse
    {
        abort_unless(in_array($provider, ['fake', 'paygate'], true), 404);
        abort_if($provider === 'fake' && config('glowup.payment_driver') !== 'fake', 404);

        $result = $payments->gateway($provider)->verifyWebhook($request);
        if ($result === null) {
            Log::warning('Webhook paiement non authentique', ['provider' => $provider, 'ip' => $request->ip()]);
            abort(403);
        }

        $payment = Payment::where('provider', $provider)->where('provider_ref', $result['provider_ref'])->firstOrFail();

        return $payments->apply($payment, $result) === 'amount_mismatch'
            ? response()->json(['message' => 'Montant inattendu.'], 422)
            : response()->json(['message' => 'OK']);
    }
}
