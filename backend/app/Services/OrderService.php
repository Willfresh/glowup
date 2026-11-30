<?php

namespace App\Services;

use App\Models\Order;
use App\Models\Product;
use App\Models\Salon;
use App\Models\User;
use App\Notifications\NewOrder;
use App\Notifications\OrderUpdated;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/** Commandes de la boutique des salons (CONCEPTION §18, risques B1–B8). */
class OrderService
{
    /** B3 : commandes encore à confirmer, par cliente et par salon. */
    public const MAX_PENDING_PER_SALON = 3;

    /**
     * @param  array{items: list<array{product_id: int, quantity: int}>, fulfillment: string, payment_mode: string,
     *     delivery_lat?: float|null, delivery_lng?: float|null, delivery_address?: string|null, note?: string|null}  $data
     */
    public function create(User $user, Salon $salon, array $data): Order
    {
        $order = DB::transaction(function () use ($user, $salon, $data) {
            abort_if(
                $user->orders()->where('salon_id', $salon->id)->where('status', 'pending')->count() >= self::MAX_PENDING_PER_SALON,
                429,
                'Vous avez déjà des commandes en attente chez ce salon. Attendez sa réponse avant d\'en passer une autre.'
            );

            // Plusieurs lignes pour un même article : regroupées.
            $quantities = [];
            foreach ($data['items'] as $line) {
                $quantities[$line['product_id']] = ($quantities[$line['product_id']] ?? 0) + $line['quantity'];
            }
            $products = $salon->products()->whereKey(array_keys($quantities))
                ->where('is_active', true)->where('in_stock', true)->get()->keyBy('id');

            // B2 : article d'un autre salon, masqué ou épuisé.
            if ($products->count() !== count($quantities)) {
                throw ValidationException::withMessages(['items' => 'Un article n\'est plus disponible. Actualisez la boutique.']);
            }
            if (max($quantities) > 10) {
                throw ValidationException::withMessages(['items' => '10 exemplaires au plus par article.']);
            }

            $delivery = $data['fulfillment'] === 'delivery';
            $order = Order::forceCreate([
                'reference' => $this->newReference(),
                'user_id' => $user->id,
                'salon_id' => $salon->id,
                'status' => 'pending',
                'fulfillment' => $data['fulfillment'],
                'delivery_lat' => $delivery ? ($data['delivery_lat'] ?? null) : null,
                'delivery_lng' => $delivery ? ($data['delivery_lng'] ?? null) : null,
                'delivery_address' => $delivery ? ($data['delivery_address'] ?? null) : null,
                'payment_mode' => $data['payment_mode'],
                'payment_status' => $data['payment_mode'] === 'online' ? 'unpaid' : 'on_site',
                // B1 : total calculé ici, à partir des prix en base.
                'total' => $products->sum(fn (Product $p) => $p->price * $quantities[$p->id]),
                'note' => $data['note'] ?? null,
            ]);
            foreach ($products as $p) {
                $order->items()->forceCreate([
                    'product_id' => $p->id,
                    'name' => $p->name,
                    'unit_price' => $p->price,
                    'quantity' => $quantities[$p->id],
                ]);
            }

            return $order;
        });

        $salon->owner?->notify(new NewOrder($order));

        return $order;
    }

    /** Le salon fait avancer la commande : confirm → ready → complete. */
    public function advance(Order $order, string $action): Order
    {
        [$from, $to] = match ($action) {
            'confirm' => [['pending'], 'confirmed'],
            'ready' => [['confirmed'], 'ready'],
            'complete' => [['confirmed', 'ready'], 'completed'],
        };

        $order = DB::transaction(function () use ($order, $from, $to) {
            $o = Order::whereKey($order->id)->lockForUpdate()->first();
            abort_unless(in_array($o->status, $from, true), 409, match ($to) {
                'ready' => 'Confirmez d\'abord la commande.',
                default => 'Cette commande a déjà changé de statut. Actualisez.',
            });
            $o->forceFill(['status' => $to])->save();

            return $o;
        });

        if (in_array($to, ['confirmed', 'ready'], true)) {
            $order->user?->notify(new OrderUpdated($order, $to));
        }

        return $order;
    }

    /** B5 : annuler. Payée en ligne puis annulée par le salon → remboursement dû. */
    public function cancel(Order $order, string $by, ?string $reason = null): Order
    {
        $order = DB::transaction(function () use ($order, $by, $reason) {
            $o = Order::whereKey($order->id)->lockForUpdate()->first();
            if ($by === 'client') {
                abort_unless($o->canBeCancelledByClient(), 409, $o->payment_status === 'paid'
                    ? 'Commande déjà payée : écrivez au salon pour l\'annuler.'
                    : 'Cette commande ne peut plus être annulée.');
            } else {
                abort_unless($o->isOpen(), 409, 'Cette commande est déjà terminée ou annulée.');
            }
            $o->forceFill([
                'status' => 'cancelled',
                'cancelled_by' => $by,
                'cancel_reason' => $reason,
                'cancelled_at' => now(),
                'payment_status' => $o->payment_status === 'paid' ? 'refund_due' : $o->payment_status,
            ])->save();

            return $o;
        });

        $notifiable = $by === 'client' ? $order->salon?->owner : $order->user;
        $notifiable?->notify(new OrderUpdated($order, 'cancelled'));

        return $order;
    }

    private function newReference(): string
    {
        do {
            $ref = 'GC'.Str::upper(Str::random(6));
        } while (! preg_match('/^GC[A-Z0-9]{6}$/', $ref) || Order::where('reference', $ref)->exists());

        return $ref;
    }
}
