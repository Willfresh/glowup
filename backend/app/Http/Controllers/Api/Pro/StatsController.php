<?php

namespace App\Http\Controllers\Api\Pro;

use App\Models\Booking;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Revenus : on compte les RDV payés (en ligne, ou au salon pour ceux qu'il a
 * ajoutés lui-même, S12) confirmés ou honorés. Les annulés,
 * absents et impayés n'entrent pas dans le chiffre d'affaires.
 */
class StatsController extends ProController
{
    private const EARNING = ['confirmed', 'completed'];

    public function __invoke(Request $request): JsonResponse
    {
        $salon = $this->salon($request);
        $now = CarbonImmutable::now(config('glowup.timezone'));

        $period = function (CarbonImmutable $from, CarbonImmutable $to) use ($salon) {
            $base = Booking::where('salon_id', $salon->id)
                ->where('starts_at', '>=', $from->utc())->where('starts_at', '<', $to->utc());
            $earning = (clone $base)->whereIn('status', self::EARNING)->whereIn('payment_status', ['paid', 'on_site']);

            return [
                'bookings' => (clone $earning)->count(),
                'revenue' => (int) (clone $earning)->sum('price'),
                'no_show' => (clone $base)->where('status', 'no_show')->count(),
                'cancelled' => (clone $base)->where('status', 'cancelled')->count(),
            ];
        };

        $today = $now->startOfDay();
        $week = $now->startOfWeek(); // lundi
        $month = $now->startOfMonth();

        $top = Booking::query()
            ->join('services', 'services.id', '=', 'bookings.service_id')
            ->where('bookings.salon_id', $salon->id)
            ->whereIn('bookings.status', self::EARNING)
            ->where('bookings.starts_at', '>=', $month->utc())
            ->where('bookings.starts_at', '<', $month->addMonth()->utc())
            ->groupBy('services.id', 'services.name')
            ->orderByRaw('COUNT(*) DESC')
            ->limit(5)
            ->selectRaw('services.id, services.name, COUNT(*) as count, SUM(bookings.price) as revenue')
            ->get()
            ->map(fn ($r) => ['id' => $r->id, 'name' => $r->name, 'count' => (int) $r->count, 'revenue' => (int) $r->revenue]);

        return response()->json(['data' => [
            'today' => $period($today, $today->addDay()),
            'week' => $period($week, $week->addWeek()),
            'month' => $period($month, $month->addMonth()),
            'top_services' => $top,
            'rating_avg' => round((float) $salon->rating_avg, 1),
            'rating_count' => (int) $salon->rating_count,
        ]]);
    }
}
