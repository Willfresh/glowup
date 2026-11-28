<?php

namespace App\Payments;

use App\Models\Booking;
use App\Models\Payment;
use App\Notifications\BookingConfirmed;
use App\Notifications\NewBooking;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use InvalidArgumentException;

/**
 * Choix de la passerelle + application idempotente des résultats de paiement.
 */
class PaymentManager
{
    public const METHODS = ['tmoney', 'flooz', 'card'];

    /** Nom du prestataire pour un moyen de paiement. */
    public function providerFor(string $method): string
    {
        if (config('glowup.payment_driver') === 'fake') {
            return 'fake';
        }

        return $method === 'card' ? 'flutterwave' : 'paygate';
    }

    public function gateway(string $provider): PaymentGateway
    {
        return match ($provider) {
            'fake' => app(FakeGateway::class),
            'paygate' => app(PayGateGateway::class),
            default => throw new InvalidArgumentException("Prestataire inconnu : {$provider}"),
        };
    }

    public function start(Booking $booking, string $method, ?string $phone): Payment
    {
        $provider = $this->providerFor($method);
        abort_if($provider === 'flutterwave', 422, 'Le paiement par carte arrive bientôt. Utilisez T-Money ou Flooz.');

        $payment = $booking->payments()->forceCreate([
            'booking_id' => $booking->id,
            'provider' => $provider,
            'amount' => $booking->price,
            'status' => 'pending',
            'payload' => ['method' => $method],
        ]);

        $result = $this->gateway($provider)->initiate($payment, $method, $phone);
        $payment->forceFill([
            'provider_ref' => $result['provider_ref'],
            'payload' => ['method' => $method, 'instructions' => $result['instructions'], 'redirect_url' => $result['redirect_url']],
        ])->save();

        return $payment;
    }

    /**
     * Applique un résultat vérifié. Idempotent : un webhook rejoué ne change rien (R3).
     *
     * @param  array{provider_ref: string, status: string, amount: int}  $result
     * @return 'ok'|'amount_mismatch'
     */
    public function apply(Payment $payment, array $result): string
    {
        return DB::transaction(function () use ($payment, $result) {
            $payment = Payment::whereKey($payment->id)->lockForUpdate()->first();

            if (in_array($payment->status, ['succeeded', 'failed'], true)) {
                return 'ok';
            }

            if ($result['status'] === 'pending') {
                return 'ok';
            }

            if ($result['status'] === 'failed') {
                $payment->forceFill(['status' => 'failed'])->save();

                return 'ok';
            }

            if ($result['amount'] !== $payment->amount) {
                Log::warning('Paiement : montant inattendu', ['payment' => $payment->id, 'recu' => $result['amount']]);
                $payment->forceFill(['status' => 'failed'])->save();

                return 'amount_mismatch';
            }

            $payment->forceFill(['status' => 'succeeded', 'paid_at' => now()])->save();

            $booking = Booking::whereKey($payment->booking_id)->lockForUpdate()->first();
            if ($booking->status === 'pending_payment') {
                $booking->forceFill(['status' => 'confirmed', 'payment_status' => 'paid', 'expires_at' => null])->save();
                // Une seule fois, au passage à « confirmé » (N5), envoyées après la transaction (N4).
                $booking->user->notify(new BookingConfirmed($booking));
                $booking->salon->owner->notify(new NewBooking($booking));
            } else {
                // Payé trop tard (expirée / annulée) : le créneau a pu être repris → à rembourser.
                $booking->forceFill(['payment_status' => 'refund_due'])->save();
            }

            return 'ok';
        });
    }
}
