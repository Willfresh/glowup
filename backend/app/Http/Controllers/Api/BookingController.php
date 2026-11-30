<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\BookingResource;
use App\Http\Resources\OrderResource;
use App\Http\Resources\PaymentResource;
use App\Models\Booking;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Salon;
use App\Payments\PaymentManager;
use App\Services\BookingService;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Resources\Json\JsonResource;

class BookingController extends Controller
{
    private const WITH = ['salon', 'service', 'payments', 'review'];

    public function index(Request $request): AnonymousResourceCollection
    {
        $bookings = $request->user()->bookings()
            ->with(self::WITH)
            ->whereNot('status', 'expired')
            ->orderByDesc('starts_at')
            ->limit(100)
            ->get();

        return BookingResource::collection($bookings);
    }

    public function store(Request $request, BookingService $service): JsonResponse
    {
        $data = $request->validate([
            'salon' => ['required', 'string', 'max:190'],
            'service_id' => ['required', 'integer'],
            'starts_at' => ['required', 'date'],
            'note' => ['nullable', 'string', 'max:280'], // C7
        ]);

        $salon = Salon::visible()->where('slug', $data['salon'])->firstOrFail();
        $srv = $salon->services()->where('is_active', true)->findOrFail($data['service_id']);

        $note = isset($data['note']) ? (trim($data['note']) ?: null) : null;
        $booking = $service->create($request->user(), $salon, $srv, CarbonImmutable::parse($data['starts_at'])->utc(), $note);

        return (new BookingResource($booking->load(self::WITH)))->response()->setStatusCode($booking->wasRecentlyCreated ? 201 : 200);
    }

    public function show(Request $request, string $reference): BookingResource
    {
        return new BookingResource($this->own($request, $reference));
    }

    public function cancel(Request $request, string $reference, BookingService $service): BookingResource
    {
        $data = $request->validate(['reason' => ['nullable', 'string', 'max:255']]);
        $booking = $service->cancelByClient($this->own($request, $reference), $data['reason'] ?? null);

        return new BookingResource($booking->load(self::WITH));
    }

    public function pay(Request $request, string $reference, PaymentManager $payments): JsonResponse
    {
        $request->merge(['phone' => $request->filled('phone') ? preg_replace('/[\s.\-()]/', '', (string) $request->input('phone')) : null]);
        $data = $request->validate([
            'method' => ['required', 'in:'.implode(',', PaymentManager::METHODS)],
            'phone' => ['nullable', 'required_unless:method,card', 'regex:/^\+?[0-9]{8,15}$/'],
        ]);

        $booking = $this->own($request, $reference);
        abort_unless(
            $booking->status === 'pending_payment' && $booking->expires_at?->isFuture(),
            409,
            'Le délai de paiement est dépassé. Refaites une réservation.'
        );

        $payment = $payments->start($booking, $data['method'], $data['phone'] ?? null);

        return (new PaymentResource($payment))->response()->setStatusCode(201);
    }

    /**
     * Démo uniquement : simule la notification du prestataire pour la
     * passerelle « fake ». Inexistant en production (voir routes/api.php).
     */
    public function simulate(Request $request, Payment $payment, PaymentManager $payments): JsonResource
    {
        $payable = $payment->order ?? $payment->booking;
        abort_unless($payment->provider === 'fake' && $payable?->user_id === $request->user()->id, 404);
        $data = $request->validate(['status' => ['required', 'in:succeeded,failed']]);

        $payments->apply($payment, ['provider_ref' => $payment->provider_ref, 'status' => $data['status'], 'amount' => $payment->amount]);

        // Commande de la boutique (CONCEPTION §18) ou rendez-vous.
        return $payable instanceof Order
            ? new OrderResource($payable->fresh()->load(['items.product', 'salon']))
            : new BookingResource($payable->fresh()->load(self::WITH));
    }

    private function own(Request $request, string $reference): Booking
    {
        return $request->user()->bookings()->with(self::WITH)->where('reference', $reference)->firstOrFail();
    }
}
