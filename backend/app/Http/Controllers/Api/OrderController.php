<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Http\Resources\PaymentResource;
use App\Models\Order;
use App\Models\Salon;
use App\Payments\PaymentManager;
use App\Services\OrderService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Validation\Rule;

/** Commandes de la boutique, côté cliente (CONCEPTION §18). */
class OrderController extends Controller
{
    private const WITH = ['items.product', 'salon'];

    public function index(Request $request): AnonymousResourceCollection
    {
        return OrderResource::collection(
            $request->user()->orders()->with(self::WITH)->latest('id')->limit(50)->get()
        );
    }

    public function store(Request $request, OrderService $orders): JsonResponse
    {
        $data = $request->validate([
            'salon' => ['required', 'string', 'max:120'],
            'items' => ['required', 'array', 'min:1', 'max:20'],
            'items.*.product_id' => ['required', 'integer'],
            'items.*.quantity' => ['required', 'integer', 'min:1', 'max:10'],
            'fulfillment' => ['required', 'in:pickup,delivery'],
            // Livraison : la position (GPS), ou à défaut une adresse décrite (localisation refusée, intérieur).
            'delivery_lat' => ['nullable', 'required_with:delivery_lng', 'numeric', 'between:-90,90'],
            'delivery_lng' => ['nullable', 'required_with:delivery_lat', 'numeric', 'between:-180,180'],
            'delivery_address' => [
                'nullable', 'string', 'max:255',
                Rule::requiredIf(fn () => $request->input('fulfillment') === 'delivery' && ! $request->filled('delivery_lat')),
                Rule::when($request->input('fulfillment') === 'delivery' && ! $request->filled('delivery_lat'), ['min:10']),
            ],
            'payment_mode' => ['required', 'in:on_site,online'],
            'note' => ['nullable', 'string', 'max:280'],
        ]);

        $salon = Salon::where('slug', $data['salon'])->where('status', 'approved')->firstOrFail();
        $order = $orders->create($request->user(), $salon, $data);

        return (new OrderResource($order->load(self::WITH)))->response()->setStatusCode(201);
    }

    public function show(Request $request, string $reference): OrderResource
    {
        return new OrderResource($this->own($request, $reference));
    }

    public function cancel(Request $request, string $reference, OrderService $orders): OrderResource
    {
        $order = $orders->cancel($this->own($request, $reference), 'client');

        return new OrderResource($order->load(self::WITH));
    }

    /** Paiement en ligne, une fois la commande confirmée par le salon (B4). */
    public function pay(Request $request, string $reference, PaymentManager $payments): JsonResponse
    {
        $request->merge(['phone' => $request->filled('phone') ? preg_replace('/[\s.\-()]/', '', (string) $request->input('phone')) : null]);
        $data = $request->validate([
            'method' => ['required', 'in:'.implode(',', PaymentManager::METHODS)],
            'phone' => ['nullable', 'required_unless:method,card', 'regex:/^\+?[0-9]{8,15}$/'],
        ]);

        $order = $this->own($request, $reference);
        abort_unless($order->canPay(), 409, $order->status === 'pending'
            ? 'Le salon doit d\'abord confirmer qu\'il a vos articles.'
            : 'Cette commande ne peut pas être payée en ligne.');

        $payment = $payments->start($order, $data['method'], $data['phone'] ?? null);

        return (new PaymentResource($payment))->response()->setStatusCode(201);
    }

    private function own(Request $request, string $reference): Order
    {
        return $request->user()->orders()->with(self::WITH)->where('reference', $reference)->firstOrFail();
    }
}
