<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProBookingResource;
use App\Models\Booking;
use App\Services\BookingService;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\Builder;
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
