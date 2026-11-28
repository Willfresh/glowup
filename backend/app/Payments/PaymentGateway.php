<?php

namespace App\Payments;

use App\Models\Payment;
use Illuminate\Http\Request;

/**
 * Contrat commun des passerelles (PayGate, Flutterwave, Fake) — risque R10 :
 * le reste de l'application ne connaît que cette interface.
 */
interface PaymentGateway
{
    /**
     * Démarre le paiement auprès du prestataire. Renvoie la référence du
     * prestataire et les consignes à afficher (ex. « Validez sur votre téléphone »)
     * ou une URL de paiement.
     *
     * @return array{provider_ref: string, instructions: string, redirect_url: ?string}
     */
    public function initiate(Payment $payment, string $method, ?string $phone): array;

    /**
     * Vérifie l'authenticité d'une notification (signature et/ou contre-appel
     * serveur à serveur) et la traduit. `null` = notification non authentique.
     *
     * @return array{provider_ref: string, status: 'succeeded'|'failed'|'pending', amount: int}|null
     */
    public function verifyWebhook(Request $request): ?array;
}
