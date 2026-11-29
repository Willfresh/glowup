<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use Carbon\CarbonImmutable;

/**
 * Calcule les créneaux réservables d'une prestation pour un jour donné.
 *
 * - Horaires d'ouverture en heure locale (config glowup.timezone), base en UTC (R8).
 * - Un créneau doit tenir entièrement dans une plage d'ouverture.
 * - Capacité : nombre de réservations qui chevauchent le créneau < `seats` (R1).
 *   (Approche prudente : on compte tout chevauchement, quitte à refuser un
 *   créneau qui tiendrait avec un placement plus fin des postes.)
 * - Les réservations impayées expirées ne bloquent plus (R2).
 */
class SlotService
{
    /**
     * @param  CarbonImmutable|null  $earliest  premier départ possible (défaut : maintenant + délai de réservation)
     * @return list<array{time: string, starts_at: string}>
     */
    public function forDate(Salon $salon, Service $service, string $date, ?CarbonImmutable $earliest = null): array
    {
        $tz = config('glowup.timezone');
        $day = CarbonImmutable::createFromFormat('Y-m-d', $date, $tz)->startOfDay();

        if ($salon->closures()->where('date', $day->toDateString())->exists()) {
            return [];
        }

        $ranges = $salon->openingHours()->where('weekday', $day->dayOfWeekIso)->get();
        if ($ranges->isEmpty()) {
            return [];
        }

        $duration = $service->duration_min;
        $step = (int) config('glowup.slot_step');
        $earliest ??= CarbonImmutable::now()->addMinutes((int) config('glowup.min_lead'));

        $bookings = Booking::query()
            ->where('salon_id', $salon->id)
            ->occupying()
            ->where('starts_at', '<', $day->endOfDay()->utc())
            ->where('ends_at', '>', $day->utc())
            ->get(['starts_at', 'ends_at']);

        $slots = [];
        foreach ($ranges as $range) {
            $start = $day->setTimeFromTimeString($range->opens_at);
            $close = $day->setTimeFromTimeString($range->closes_at);

            for ($t = $start; $t->addMinutes($duration) <= $close; $t = $t->addMinutes($step)) {
                if ($t < $earliest) {
                    continue;
                }
                $end = $t->addMinutes($duration);
                $overlaps = $bookings->filter(
                    fn ($b) => $b->starts_at < $end && $b->ends_at > $t
                )->count();

                if ($overlaps < $salon->seats) {
                    $slots[] = [
                        'time' => $t->format('H:i'),
                        'starts_at' => $t->utc()->toIso8601ZuluString(),
                    ];
                }
            }
        }

        return $slots;
    }
}
