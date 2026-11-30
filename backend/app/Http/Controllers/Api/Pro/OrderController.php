<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Services\OrderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Commandes reçues par le salon (CONCEPTION §18). */
class OrderController extends ProController
{
    private const WITH = ['items.product', 'user', 'salon'];

    /** `?status=open` (par défaut) : en cours ; `done` : terminées ou annulées. */
    public function index(Request $request): JsonResponse
    {
        $data = $request->validate(['status' => ['nullable', 'in:open,done']]);
        $open = ($data['status'] ?? 'open') === 'open';

        $orders = $this->salon($request)->orders()->with(self::WITH)
            ->when($open, fn ($q) => $q->whereIn('status', Order::OPEN), fn ($q) => $q->whereNotIn('status', Order::OPEN))
            ->latest('id')->limit(100)->get();

        return response()->json(['data' => $orders->map(fn (Order $o) => OrderResource::forSalon($o)->resolve($request))->values()]);
    }

    public function show(Request $request, string $reference): OrderResource
    {
        return OrderResource::forSalon($this->own($request, $reference));
    }

    /** confirm | ready | complete */
    public function advance(Request $request, string $reference, string $action, OrderService $orders): OrderResource
    {
        abort_unless(in_array($action, ['confirm', 'ready', 'complete'], true), 404);
        $order = $orders->advance($this->own($request, $reference), $action);

        return OrderResource::forSalon($order->load(self::WITH));
    }

    public function cancel(Request $request, string $reference, OrderService $orders): OrderResource
    {
        $data = $request->validate(['reason' => ['nullable', 'string', 'max:255']]);
        $order = $orders->cancel($this->own($request, $reference), 'salon', $data['reason'] ?? null);

        return OrderResource::forSalon($order->load(self::WITH));
    }

    private function own(Request $request, string $reference): Order
    {
        return $this->salon($request)->orders()->with(self::WITH)->where('reference', $reference)->firstOrFail();
    }
}
