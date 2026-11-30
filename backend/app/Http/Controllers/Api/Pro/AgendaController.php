<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProBookingResource;
use App\Models\Booking;
use App\Services\BookingService;
use App\Services\SlotService;
use App\Support\Phone;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\DB;

class AgendaController extends ProController
{
    /** RDV d'une période (dates locales incluses ; par défaut aujourd'hui + 6 jours). */
    public function index(Request $request): AnonymousResourceCollection
    {
        $salon = $this->salon($request);
        $tz = config('glowup.timezone');

        $data = $request->validate([
            'from' => ['nullable', 'date_format:Y-m-d'],
            'to' => ['nullable', 'date_format:Y-m-d', 'after_or_equal:from'],
        ]);
        $from = isset($data['from'])
            ? CarbonImmutable::createFromFormat('Y-m-d', $data['from'], $tz)->startOfDay()
            : CarbonImmutable::now($tz)->startOfDay();
        $to = isset($data['to'])
            ? CarbonImmutable::createFromFormat('Y-m-d', $data['to'], $tz)->startOfDay()->addDay()
            : $from->addDays(7);
        abort_if($from->diffInDays($to) > 62, 422, 'Période trop longue (2 mois maximum).');

        $bookings = Booking::with(['user', 'service'])
            ->where('salon_id', $salon->id)
            // Les impayés expirés n'ont jamais été de vrais RDV.
            ->where(fn (Builder $q) => $q->whereNot('status', 'expired'))
            ->where('starts_at', '>=', $from->utc())
            ->where('starts_at', '<', $to->utc())
            ->orderBy('starts_at')
            ->limit(500)
            ->get();

        return ProBookingResource::collection($bookings);
    }

    /** Créneaux libres vus par le salon : sans le délai de réservation en ligne. */
    public function slots(Request $request, SlotService $slots): JsonResponse
    {
        $salon = $this->salon($request);
        $data = $request->validate([
            'service_id' => ['required', 'integer'],
            'date' => ['required', 'date_format:Y-m-d'],
        ]);
        $srv = $salon->services()->where('is_active', true)->findOrFail($data['service_id']);

        return response()->json(['data' => [
            'date' => $data['date'],
            'slots' => $slots->forDate($salon, $srv, $data['date'], CarbonImmutable::now()->subMinutes(30)),
        ]]);
    }

    /** Rendez-vous pris par téléphone ou client de passage (S10, S11). */
    public function store(Request $request, BookingService $service): JsonResponse
    {
        $salon = $this->salon($request);
        if ($request->filled('client_phone')) {
            $request->merge(['client_phone' => Phone::normalize($request->input('client_phone'))]);
        }
        $data = $request->validate([
            'service_id' => ['required', 'integer'],
            'starts_at' => ['required', 'date'],
            'note' => ['nullable', 'string', 'max:280'], // C7
            'client_name' => ['required', 'string', 'min:2', 'max:80'],
            'client_phone' => ['nullable', 'regex:/^\+?[0-9]{8,15}$/'],
        ], [
            'client_name.required' => 'Indiquez le nom du client.',
            'client_phone.regex' => 'Numéro de téléphone invalide.',
        ]);
        $srv = $salon->services()->where('is_active', true)->findOrFail($data['service_id']);

        $booking = $service->createBySalon(
            $salon, $srv, CarbonImmutable::parse($data['starts_at'])->utc(), trim($data['client_name']), $data['client_phone'] ?? null,
            isset($data['note']) ? (trim($data['note']) ?: null) : null,
        );

        return (new ProBookingResource($booking->load('service')))->response()->setStatusCode(201);
    }

    public function complete(Request $request, string $reference, BookingService $service): ProBookingResource
    {
        return $this->act($request, $reference, fn (Booking $b) => $service->complete($b));
    }

    public function noShow(Request $request, string $reference, BookingService $service): ProBookingResource
    {
        return $this->act($request, $reference, fn (Booking $b) => $service->markNoShow($b));
    }

    public function cancel(Request $request, string $reference, BookingService $service): ProBookingResource
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:255']], [
            'reason.required' => 'Indiquez un motif : il sera transmis au client.',
        ]);

        return $this->act($request, $reference, fn (Booking $b) => $service->cancelBySalon($b, $data['reason']));
    }

    private function act(Request $request, string $reference, callable $action): ProBookingResource
    {
        $salon = $this->salon($request);

        $booking = DB::transaction(function () use ($salon, $reference, $action) {
            $b = Booking::where('salon_id', $salon->id)->where('reference', $reference)->lockForUpdate()->firstOrFail();

            return $action($b);
        });

        return new ProBookingResource($booking->load(['user', 'service']));
    }
}
