<?php

namespace App\Payments;

use App\Models\Booking;
use App\Models\Order;
use App\Models\Payment;
use App\Notifications\BookingConfirmed;
use App\Notifications\NewBooking;
use App\Notifications\OrderUpdated;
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
            // X3 : en production, la démo (secret public par défaut) ne doit jamais encaisser.
            abort_unless(self::fakeAllowed(), 503, 'Le paiement est momentanément indisponible.');

            return 'fake';
        }

        return $method === 'card' ? 'flutterwave' : 'paygate';
    }

    /** Passerelle de démonstration : choisie dans la config et hors production (X3). */
    public static function fakeAllowed(): bool
    {
        return config('glowup.payment_driver') === 'fake' && ! app()->isProduction();
    }

    public function gateway(string $provider): PaymentGateway
    {
        abort_if($provider === 'fake' && ! self::fakeAllowed(), 404);

        return match ($provider) {
            'fake' => app(FakeGateway::class),
            'paygate' => app(PayGateGateway::class),
            default => throw new InvalidArgumentException("Prestataire inconnu : {$provider}"),
        };
    }

    /** Fenêtre pendant laquelle un nouvel appui sur « Payer » réutilise la demande en cours. */
    private const RETRY_REUSE_MINUTES = 2;

    /** Démarre le paiement d'un RDV ou d'une commande de la boutique (CONCEPTION §18). */
    public function start(Booking|Order $booking, string $method, ?string $phone): Payment
    {
        $provider = $this->providerFor($method);
        abort_if($provider === 'flutterwave', 422, 'Le paiement par carte arrive bientôt. Utilisez T-Money ou Flooz.');

        // U4 : réponse perdue (réseau faible) puis nouvel appui sur « Payer » : on renvoie
        // la demande en cours au lieu d'en créer une 2e (deux invites, risque de payer deux fois).
        $phoneHash = $phone ? hash('sha256', $phone) : null;
        $recent = $booking->payments()->where('status', 'pending')
            ->where('created_at', '>=', now()->subMinutes(self::RETRY_REUSE_MINUTES))
            ->latest('id')->get()
            ->first(fn (Payment $p) => ($p->payload['method'] ?? null) === $method && ($p->payload['phone_hash'] ?? null) === $phoneHash);
        if ($recent) {
            return $recent;
        }

        $payment = $booking->payments()->forceCreate([
            'provider' => $provider,
            'amount' => $booking instanceof Order ? $booking->total : $booking->price,
            'status' => 'pending',
            'payload' => ['method' => $method, 'phone_hash' => $phoneHash],
        ]);

        $result = $this->gateway($provider)->initiate($payment, $method, $phone);
        $payment->forceFill([
            'provider_ref' => $result['provider_ref'],
            'payload' => [
                'method' => $method, 'phone_hash' => $phoneHash,
                'instructions' => $result['instructions'], 'redirect_url' => $result['redirect_url'],
            ],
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

            if ($payment->order_id !== null) {
                return $this->applyToOrder($payment);
            }

            $booking = Booking::whereKey($payment->booking_id)->lockForUpdate()->first();

            // U5 : RDV déjà payé par une autre demande : ce paiement est un doublon à
            // rembourser ; le rendez-vous, lui, reste confirmé et payé.
            if ($booking->payment_status === 'paid') {
                $payment->forceFill(['status' => 'duplicate', 'paid_at' => now()])->save();
                Log::warning('Paiement en double à rembourser', ['payment' => $payment->id, 'booking' => $booking->reference]);

                return 'ok';
            }

            $payment->forceFill(['status' => 'succeeded', 'paid_at' => now()])->save();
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

    /** Commande payée. Déjà payée → doublon à rembourser (B8) ; annulée entre-temps → remboursement dû (B5). */
    private function applyToOrder(Payment $payment): string
    {
        $order = Order::whereKey($payment->order_id)->lockForUpdate()->first();

        if ($order->payment_status === 'paid') {
            $payment->forceFill(['status' => 'duplicate', 'paid_at' => now()])->save();
            Log::warning('Paiement de commande en double à rembourser', ['payment' => $payment->id, 'order' => $order->reference]);

            return 'ok';
        }

        $payment->forceFill(['status' => 'succeeded', 'paid_at' => now()])->save();
        if ($order->isOpen()) {
            $order->forceFill(['payment_status' => 'paid'])->save();
            $order->salon->owner?->notify(new OrderUpdated($order, 'paid'));
        } else {
            $order->forceFill(['payment_status' => 'refund_due'])->save();
        }

        return 'ok';
    }
}
