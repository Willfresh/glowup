<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProSalonResource;
use App\Models\AdminLog;
use App\Models\Booking;
use App\Models\Message;
use App\Models\Order;
use App\Models\Payment;
use App\Models\Review;
use App\Models\Salon;
use App\Models\User;
use App\Notifications\RefundIssued;
use App\Notifications\SalonApproved;
use App\Notifications\SalonRejected;
use App\Support\Media;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Espace admin (web). Chaque action qui modifie quelque chose est journalisée
 * dans `admin_logs` (risque A7).
 */
class AdminController extends Controller
{
    private const SALON_WITH = ['owner', 'photos', 'openingHours', 'closures', 'services'];

    // ---------- Tableau de bord ----------

    public function stats(): JsonResponse
    {
        $tz = config('glowup.timezone');
        $today = CarbonImmutable::now($tz)->startOfDay();
        $month = CarbonImmutable::now($tz)->startOfMonth();
        $earning = fn () => Booking::whereIn('status', ['confirmed', 'completed'])->where('payment_status', 'paid');
        $inPeriod = fn ($q, CarbonImmutable $from, CarbonImmutable $to) => $q
            ->where('starts_at', '>=', $from->utc())->where('starts_at', '<', $to->utc());

        $salons = Salon::query()->selectRaw('status, COUNT(*) as n')->groupBy('status')->pluck('n', 'status');
        $refunds = Booking::where('payment_status', 'refund_due');
        $duplicates = Payment::where('status', 'duplicate');

        return response()->json(['data' => [
            'users' => [
                'clients' => User::where('role', User::ROLE_CLIENT)->count(),
                'pros' => User::where('role', User::ROLE_SALON)->count(),
                'suspended' => User::where('status', 'suspended')->count(),
            ],
            'salons' => [
                'pending' => (int) ($salons['pending'] ?? 0),
                'approved' => (int) ($salons['approved'] ?? 0),
                'rejected' => (int) ($salons['rejected'] ?? 0),
                'suspended' => (int) ($salons['suspended'] ?? 0),
            ],
            'bookings' => [
                'today' => $inPeriod($earning(), $today, $today->addDay())->count(),
                'month' => $inPeriod($earning(), $month, $month->addMonth())->count(),
            ],
            'revenue' => [
                'month' => (int) $inPeriod($earning(), $month, $month->addMonth())->sum('price'),
            ],
            'refunds_due' => [
                'count' => (clone $refunds)->count(),
                'amount' => (int) (clone $refunds)->sum('price'),
            ],
            'duplicate_payments' => [
                'count' => (clone $duplicates)->count(),
                'amount' => (int) (clone $duplicates)->sum('amount'),
            ],
            'reviews_reported' => Review::whereNotNull('reported_at')->where('status', 'visible')->count(),
            'messages_reported' => Message::whereNotNull('reported_at')->whereNull('hidden_at')->count(),
        ]]);
    }

    // ---------- Salons ----------

    public function salons(Request $request): JsonResponse
    {
        $data = $request->validate([
            'status' => ['nullable', 'in:pending,approved,rejected,suspended,deleted'],
            'q' => ['nullable', 'string', 'max:80'],
        ]);

        $salons = Salon::with('owner')->withCount(['services', 'photos'])
            ->when($data['status'] ?? null, fn ($q, $s) => $q->where('status', $s))
            ->orderByRaw("CASE status WHEN 'pending' THEN 0 ELSE 1 END")
            ->latest('id')
            ->limit(500)
            ->get();

        // Recherche insensible aux accents (« elea » trouve « Éléa ») : faite en PHP,
        // le volume admin reste modeste. À passer sur une colonne normalisée si besoin.
        if ($q = trim($data['q'] ?? '')) {
            $needle = Str::lower(Str::ascii($q));
            $salons = $salons->filter(fn (Salon $s) => Str::contains(
                Str::lower(Str::ascii(implode(' ', [$s->name, $s->city, $s->district, $s->owner?->name, $s->owner?->phone]))),
                $needle,
            ));
        }

        return response()->json(['data' => $salons->take(100)->map(fn (Salon $s) => $this->salonRow($s))->values()]);
    }

    public function salon(Salon $salon): JsonResponse
    {
        return $this->salonResponse($salon);
    }

    public function approve(Request $request, Salon $salon): JsonResponse
    {
        abort_unless(in_array($salon->status, ['pending', 'rejected'], true), 409, 'Ce salon n\'est pas en attente de validation.');

        // A2 : un salon visible doit pouvoir être réservé.
        $missing = array_filter([
            $salon->services()->where('is_active', true)->doesntExist() ? 'au moins une prestation' : null,
            $salon->openingHours()->doesntExist() ? 'ses horaires' : null,
        ]);
        abort_if($missing !== [], 422, 'Impossible de valider : le salon doit renseigner '.implode(' et ', $missing).'.');

        $salon->forceFill(['status' => 'approved', 'approved_at' => now(), 'rejection_reason' => null])->save();
        AdminLog::record($request->user(), 'salon.approve', 'salon', $salon->id);
        $salon->owner?->notify(new SalonApproved($salon));

        return $this->salonResponse($salon);
    }

    public function reject(Request $request, Salon $salon): JsonResponse
    {
        $reason = $this->reason($request);
        abort_unless($salon->status === 'pending', 409, 'Seul un salon en attente peut être refusé. Suspendez-le plutôt.');

        $salon->forceFill(['status' => 'rejected', 'rejection_reason' => $reason])->save();
        AdminLog::record($request->user(), 'salon.reject', 'salon', $salon->id, ['reason' => $reason]);
        $salon->owner?->notify(new SalonRejected($salon));

        return $this->salonResponse($salon);
    }

    public function suspend(Request $request, Salon $salon): JsonResponse
    {
        $reason = $this->reason($request);
        abort_unless($salon->status === 'approved', 409, 'Seul un salon en ligne peut être suspendu.');

        $salon->forceFill(['status' => 'suspended', 'rejection_reason' => $reason])->save();
        AdminLog::record($request->user(), 'salon.suspend', 'salon', $salon->id, ['reason' => $reason]);

        // Les RDV déjà payés restent : l'admin décide au cas par cas (annulation, remboursement).
        $upcoming = Booking::where('salon_id', $salon->id)->where('status', 'confirmed')
            ->where('starts_at', '>', now())->count();

        return $this->salonResponse($salon, ['upcoming_bookings' => $upcoming]);
    }

    public function reactivate(Request $request, Salon $salon): JsonResponse
    {
        abort_unless($salon->status === 'suspended', 409, 'Ce salon n\'est pas suspendu.');

        $salon->forceFill(['status' => 'approved', 'rejection_reason' => null])->save();
        AdminLog::record($request->user(), 'salon.reactivate', 'salon', $salon->id);

        return $this->salonResponse($salon);
    }

    // ---------- Comptes ----------

    public function users(Request $request): JsonResponse
    {
        $data = $request->validate([
            'role' => ['nullable', 'in:client,salon,admin'],
            'status' => ['nullable', 'in:active,suspended,deleted'],
            'q' => ['nullable', 'string', 'max:80'],
        ]);

        $users = User::query()
            ->when($data['role'] ?? null, fn ($q, $r) => $q->where('role', $r))
            ->when($data['status'] ?? null, fn ($q, $s) => $q->where('status', $s))
            ->when(trim($data['q'] ?? ''), function ($q, $text) {
                $phone = preg_replace('/[\s.\-()]/', '', $text);
                $q->where(fn ($w) => $w->where('name', 'like', "%{$text}%")
                    ->orWhere('email', 'like', "%{$text}%")
                    ->orWhere('phone', 'like', "%{$phone}%"));
            })
            ->withCount('bookings')
            ->latest('id')
            ->limit(100)
            ->get();

        return response()->json(['data' => $users->map(fn (User $u) => $this->userRow($u))->values()]);
    }

    public function suspendUser(Request $request, User $user): JsonResponse
    {
        $reason = $this->reason($request);
        // A4 : pas d'auto-suspension, pas de suspension d'un autre admin.
        abort_if($user->is($request->user()) || $user->isAdmin(), 403, 'Un compte administrateur ne peut pas être suspendu ici.');
        abort_if($user->status === 'deleted', 409, 'Ce compte a été supprimé par son titulaire.');

        DB::transaction(function () use ($user) {
            $user->forceFill(['status' => 'suspended'])->save();
            $user->tokens()->delete(); // A5 : fin des sessions ouvertes
        });
        AdminLog::record($request->user(), 'user.suspend', 'user', $user->id, ['reason' => $reason]);

        return response()->json(['data' => $this->userRow($user->loadCount('bookings'))]);
    }

    public function reactivateUser(Request $request, User $user): JsonResponse
    {
        abort_unless($user->status === 'suspended', 409, 'Ce compte n\'est pas suspendu.');

        $user->forceFill(['status' => 'active'])->save();
        AdminLog::record($request->user(), 'user.reactivate', 'user', $user->id);

        return response()->json(['data' => $this->userRow($user->loadCount('bookings'))]);
    }

    // ---------- Remboursements ----------

    public function refunds(): JsonResponse
    {
        $bookings = Booking::with(['user', 'salon', 'service', 'payments'])
            ->where('payment_status', 'refund_due')
            ->orderBy('cancelled_at')
            ->limit(200)
            ->get();

        return response()->json(['data' => $bookings->map(fn (Booking $b) => $this->refundRow($b))->values()]);
    }

    public function markRefunded(Request $request, string $reference): JsonResponse
    {
        $data = $request->validate(['note' => ['nullable', 'string', 'max:255']]);

        $booking = DB::transaction(function () use ($reference) {
            $b = Booking::where('reference', $reference)->lockForUpdate()->firstOrFail();
            abort_unless($b->payment_status === 'refund_due', 409, 'Aucun remboursement n\'est attendu pour ce rendez-vous.');
            $b->forceFill(['payment_status' => 'refunded'])->save();

            return $b;
        });
        AdminLog::record($request->user(), 'booking.refunded', 'booking', $booking->id,
            array_filter(['reference' => $booking->reference, 'amount' => $booking->price, 'note' => $data['note'] ?? null]));
        $booking->user?->notify(new RefundIssued($booking));

        return response()->json(['data' => $this->refundRow($booking->load(['user', 'salon', 'service', 'payments']))]);
    }

    /** U5 : paiements reçus en double pour un même RDV (réseau faible), à rembourser. */
    public function duplicatePayments(): JsonResponse
    {
        $payments = Payment::with(['booking.user', 'booking.salon', 'booking.service', 'order.user', 'order.salon'])
            ->where('status', 'duplicate')->orderBy('paid_at')->limit(200)->get();

        return response()->json(['data' => $payments->map(fn (Payment $p) => $this->duplicateRow($p))->values()]);
    }

    public function markPaymentRefunded(Request $request, Payment $payment): JsonResponse
    {
        $data = $request->validate(['note' => ['nullable', 'string', 'max:255']]);
        $payment = DB::transaction(function () use ($payment) {
            $p = Payment::whereKey($payment->id)->lockForUpdate()->first();
            abort_unless($p->status === 'duplicate', 409, "Ce paiement n'est pas un doublon à rembourser.");
            $p->forceFill(['status' => 'refunded'])->save();

            return $p;
        });
        AdminLog::record($request->user(), 'payment.refunded', 'payment', $payment->id,
            array_filter(['booking' => $payment->reference(), 'amount' => $payment->amount, 'note' => $data['note'] ?? null]));

        return response()->json(['data' => $this->duplicateRow($payment->load(['booking.user', 'booking.salon', 'booking.service']))]);
    }

    private function duplicateRow(Payment $p): array
    {
        $b = $p->booking;

        return [
            'id' => $p->id,
            'status' => $p->status,
            'amount' => $p->amount,
            'method' => $p->payload['method'] ?? null,
            'provider_ref' => $p->provider_ref,
            'paid_at' => $p->paid_at?->toIso8601ZuluString(),
            'booking' => [
                'reference' => $b?->reference,
                'starts_at' => $b?->starts_at?->toIso8601ZuluString(),
                'service' => $b?->service?->name,
                'salon' => $b?->salon?->name,
                'client' => ['name' => $b?->user?->name, 'phone' => $b?->user?->phone],
            ],
            // Doublon sur une commande de la boutique (CONCEPTION §18).
            'order' => $p->order ? [
                'reference' => $p->order->reference,
                'salon' => $p->order->salon?->name,
                'client' => ['name' => $p->order->user?->name, 'phone' => $p->order->user?->phone],
            ] : null,
        ];
    }

    /** B5 : commandes payées en ligne puis annulées par le salon, à rembourser. */
    public function orderRefunds(): JsonResponse
    {
        $orders = Order::with(['user', 'salon', 'items'])->where('payment_status', 'refund_due')
            ->orderBy('cancelled_at')->limit(200)->get();

        return response()->json(['data' => $orders->map(fn (Order $o) => $this->orderRefundRow($o))->values()]);
    }

    public function markOrderRefunded(Request $request, string $reference): JsonResponse
    {
        $data = $request->validate(['note' => ['nullable', 'string', 'max:255']]);
        $order = DB::transaction(function () use ($reference) {
            $o = Order::where('reference', $reference)->lockForUpdate()->firstOrFail();
            abort_unless($o->payment_status === 'refund_due', 409, 'Aucun remboursement n\'est attendu pour cette commande.');
            $o->forceFill(['payment_status' => 'refunded'])->save();

            return $o;
        });
        AdminLog::record($request->user(), 'order.refunded', 'order', $order->id,
            array_filter(['reference' => $order->reference, 'amount' => $order->total, 'note' => $data['note'] ?? null]));

        return response()->json(['data' => $this->orderRefundRow($order->load(['user', 'salon', 'items']))]);
    }

    /**
     * @return array<string, mixed>
     */
    private function orderRefundRow(Order $o): array
    {
        return [
            'reference' => $o->reference,
            'amount' => $o->total,
            'payment_status' => $o->payment_status,
            'cancelled_at' => $o->cancelled_at?->toIso8601ZuluString(),
            'cancel_reason' => $o->cancel_reason,
            'items' => $o->items->map(fn ($i) => $i->quantity.' × '.$i->name)->values(),
            'salon' => $o->salon?->name,
            'client' => ['name' => $o->user?->name, 'phone' => $o->user?->phone],
        ];
    }

    // ---------- Journal ----------

    public function logs(): JsonResponse
    {
        $logs = AdminLog::with('admin')->latest('id')->limit(100)->get();

        return response()->json(['data' => $logs->map(fn (AdminLog $l) => [
            'id' => $l->id,
            'action' => $l->action,
            'subject_type' => $l->subject_type,
            'subject_id' => $l->subject_id,
            'details' => $l->details,
            'admin' => ['id' => $l->admin?->id, 'name' => $l->admin?->name],
            'created_at' => $l->created_at?->toIso8601ZuluString(),
        ])->values()]);
    }

    // ---------- Formats ----------

    private function reason(Request $request): string
    {
        return $request->validate(['reason' => ['required', 'string', 'min:5', 'max:255']], [
            'reason.required' => 'Indiquez un motif : il sera visible par la personne concernée.',
        ])['reason'];
    }

    private function salonResponse(Salon $salon, array $meta = []): JsonResponse
    {
        $salon->load(self::SALON_WITH);
        $data = array_merge((new ProSalonResource($salon))->resolve(), [
            'owner' => $this->owner($salon),
            'created_at' => $salon->created_at?->toIso8601ZuluString(),
            'approved_at' => $salon->approved_at?->toIso8601ZuluString(),
        ]);

        return response()->json(array_filter(['data' => $data, 'meta' => $meta ?: null]));
    }

    private function salonRow(Salon $s): array
    {
        return [
            'id' => $s->id,
            'slug' => $s->slug,
            'name' => $s->name,
            'type' => $s->type,
            'city' => $s->city,
            'district' => $s->district,
            'status' => $s->status,
            'cover' => Media::url($s->cover),
            'rejection_reason' => $s->rejection_reason,
            'services_count' => (int) $s->services_count,
            'photos_count' => (int) $s->photos_count,
            'owner' => $this->owner($s),
            'created_at' => $s->created_at?->toIso8601ZuluString(),
        ];
    }

    private function owner(Salon $s): array
    {
        return ['id' => $s->owner?->id, 'name' => $s->owner?->name, 'phone' => $s->owner?->phone, 'email' => $s->owner?->email];
    }

    private function userRow(User $u): array
    {
        return [
            'id' => $u->id,
            'name' => $u->name,
            'email' => $u->email,
            'phone' => $u->phone,
            'role' => $u->role,
            'status' => $u->status,
            'bookings_count' => (int) ($u->bookings_count ?? 0),
            'created_at' => $u->created_at?->toIso8601ZuluString(),
        ];
    }

    private function refundRow(Booking $b): array
    {
        /** @var Collection $payments */
        $payments = $b->payments;
        $payment = $payments->where('status', 'succeeded')->sortByDesc('id')->first();

        return [
            'reference' => $b->reference,
            'status' => $b->status,
            'payment_status' => $b->payment_status,
            'price' => $b->price,
            'starts_at' => $b->starts_at->toIso8601ZuluString(),
            'cancelled_at' => $b->cancelled_at?->toIso8601ZuluString(),
            'cancelled_by' => $b->cancelled_by,
            'cancel_reason' => $b->cancel_reason,
            'client' => ['name' => $b->user?->name, 'phone' => $b->user?->phone],
            'salon' => ['name' => $b->salon?->name, 'slug' => $b->salon?->slug],
            'service' => $b->service?->name,
            'payment' => $payment ? [
                'provider' => $payment->provider,
                'method' => $payment->payload['method'] ?? null,
                'provider_ref' => $payment->provider_ref,
                'paid_at' => $payment->paid_at?->toIso8601ZuluString(),
            ] : null,
        ];
    }
}
