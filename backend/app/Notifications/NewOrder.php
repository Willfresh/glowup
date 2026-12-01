<?php

namespace App\Notifications;

use App\Models\Order;

/** Salon : une cliente vient de commander des articles (à confirmer). */
class NewOrder extends GlowNotification
{
    public function category(): ?string
    {
        return 'orders';
    }

    public function __construct(public Order $order)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'order.new';
    }

    public function title(object $notifiable): string
    {
        return 'Nouvelle commande';
    }

    public function body(object $notifiable): string
    {
        return sprintf('%s a commandé %s (%s, %s). Confirmez que vous avez les articles.',
            $this->order->user?->name, self::articles($this->order), self::money($this->order->total),
            $this->order->fulfillment === 'delivery' ? 'à livrer' : 'retrait au salon');
    }

    /** Écran verrouillé : sans le nom de la cliente (N3). */
    public function pushBody(object $notifiable): string
    {
        return sprintf('%s, %s. À confirmer.', self::articles($this->order), self::money($this->order->total));
    }

    public function link(): ?string
    {
        return '/pro/orders/'.$this->order->reference;
    }

    /** « 3 articles » */
    public static function articles(Order $order): string
    {
        $count = (int) $order->items()->sum('quantity');

        return $count.' article'.($count > 1 ? 's' : '');
    }
}
