<?php

namespace App\Notifications;

use App\Models\Order;

/**
 * Suivi d'une commande. Vers la cliente : confirmée, prête / en livraison, annulée par le salon.
 * Vers le salon : annulée par la cliente, payée en ligne.
 */
class OrderUpdated extends GlowNotification
{
    public function category(): ?string
    {
        return 'orders';
    }

    /**
     * @param  'confirmed'|'ready'|'cancelled'|'paid'  $event
     */
    public function __construct(public Order $order, public string $event)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'order.'.$this->event;
    }

    private function toSalon(): bool
    {
        return $this->event === 'paid' || ($this->event === 'cancelled' && $this->order->cancelled_by === 'client');
    }

    public function title(object $notifiable): string
    {
        $delivery = $this->order->fulfillment === 'delivery';

        return match ($this->event) {
            'confirmed' => 'Commande confirmée',
            'ready' => $delivery ? 'Commande en route' : 'Commande prête',
            'paid' => 'Commande payée',
            default => 'Commande annulée',
        };
    }

    public function body(object $notifiable): string
    {
        $o = $this->order;
        $salon = (string) $o->salon?->name;

        return match ($this->event) {
            'confirmed' => $o->canPay()
                ? "{$salon} a vos articles. Vous pouvez payer la commande {$o->reference} dans l'appli."
                : "{$salon} a vos articles et prépare la commande {$o->reference}.",
            'ready' => $o->fulfillment === 'delivery'
                ? "{$salon} vous livre la commande {$o->reference}."
                : "Votre commande {$o->reference} vous attend chez {$salon}.",
            'paid' => sprintf('La commande %s (%s) est payée en ligne.', $o->reference, self::money($o->total)),
            default => $this->toSalon()
                ? "La cliente a annulé la commande {$o->reference}."
                : "{$salon} a annulé la commande {$o->reference}".($o->cancel_reason ? " : {$o->cancel_reason}" : '.')
                    .($o->payment_status === 'refund_due' ? ' Vous serez remboursée.' : ''),
        };
    }

    public function link(): ?string
    {
        return ($this->toSalon() ? '/pro/orders/' : '/orders/').$this->order->reference;
    }

    protected function webPath(): string
    {
        return $this->toSalon() ? '/mon-compte' : '/commandes/'.$this->order->reference;
    }
}
