<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProSalonResource;
use App\Models\Booking;
use App\Models\Salon;
use Carbon\CarbonImmutable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\Validator;

/** Horaires (une plage par jour au MVP) et fermetures exceptionnelles. */
class ScheduleController extends ProController
{
    /** Remplace la semaine entière ; un jour absent = fermé. */
    public function hours(Request $request): ProSalonResource
    {
        $salon = $this->salon($request);

        $data = $request->validate([
            'hours' => ['present', 'array', 'max:7'],
            'hours.*.weekday' => ['required', 'integer', 'between:1,7', 'distinct'],
            'hours.*.opens_at' => ['required', 'date_format:H:i'],
            'hours.*.closes_at' => ['required', 'date_format:H:i'],
        ]);

        // La fermeture doit suivre l'ouverture (comparaison de chaînes HH:MM).
        validator($data, [])->after(function (Validator $v) use ($data) {
            foreach ($data['hours'] as $i => $h) {
                if ($h['closes_at'] <= $h['opens_at']) {
                    $v->errors()->add("hours.$i.closes_at", 'L\'heure de fermeture doit suivre l\'heure d\'ouverture.');
                }
            }
        })->validate();

        $this->refuseStrandedBookings($salon, $data['hours']);

        DB::transaction(function () use ($salon, $data) {
            $salon->openingHours()->delete();
            foreach ($data['hours'] as $h) {
                $salon->openingHours()->create($h);
            }
        });

        return new ProSalonResource($salon->load(['photos', 'openingHours', 'closures', 'services']));
    }

    /**
     * S3 bis : des horaires qui laisseraient des rendez-vous à venir hors des
     * heures d'ouverture sont refusés, comme une fermeture un jour réservé.
     *
     * @param  array<int, array{weekday:int, opens_at:string, closes_at:string}>  $hours
     */
    private function refuseStrandedBookings(Salon $salon, array $hours): void
    {
        $tz = config('glowup.timezone');
        $byDay = collect($hours)->keyBy('weekday');
        $stranded = Booking::where('salon_id', $salon->id)->occupying()
            ->where('starts_at', '>=', now())
            ->orderBy('starts_at')
            ->get()
            ->filter(function (Booking $b) use ($byDay, $tz) {
                $start = $b->starts_at->copy()->setTimezone($tz);
                $end = $b->ends_at->copy()->setTimezone($tz);
                $h = $byDay->get($start->isoWeekday());

                return ! $h || $start->format('H:i') < $h['opens_at'] || $end->format('H:i') > $h['closes_at'];
            });

        if ($stranded->isEmpty()) {
            return;
        }
        $n = $stranded->count();
        $list = $stranded->take(3)
            ->map(fn (Booking $b) => $b->starts_at->copy()->setTimezone($tz)->locale('fr')->isoFormat('ddd D MMM [à] HH:mm'))
            ->implode(', ');
        abort(409, sprintf(
            "%d rendez-vous à venir %s en dehors de ces horaires (%s%s). Gardez ces heures-là ou annulez-%s d'abord depuis l'agenda.",
            $n, $n > 1 ? 'tombent' : 'tombe', $list, $n > 3 ? '…' : '', $n > 1 ? 'les' : 'le',
        ));
    }

    public function addClosure(Request $request): JsonResponse
    {
        $salon = $this->salon($request);
        $tz = config('glowup.timezone');
        $today = CarbonImmutable::now($tz)->toDateString();

        $data = $request->validate([
            'date' => ['required', 'date_format:Y-m-d', 'after_or_equal:'.$today,
                Rule::unique('closures', 'date')->where('salon_id', $salon->id)],
            'reason' => ['nullable', 'string', 'max:120'],
        ], [
            'date.unique' => 'Ce jour est déjà marqué fermé.',
            'date.after_or_equal' => 'Choisissez aujourd\'hui ou une date future.',
        ]);

        // S3 : on ne ferme pas un jour où des clients sont attendus.
        $day = CarbonImmutable::createFromFormat('Y-m-d', $data['date'], $tz)->startOfDay();
        $count = Booking::where('salon_id', $salon->id)->occupying()
            ->where('starts_at', '>=', $day->utc())
            ->where('starts_at', '<', $day->addDay()->utc())
            ->count();
        abort_if($count > 0, 409, sprintf(
            '%d rendez-vous %s ce jour-là. Annulez-%s d\'abord depuis l\'agenda.',
            $count, $count > 1 ? 'sont prévus' : 'est prévu', $count > 1 ? 'les' : 'le',
        ));

        $closure = $salon->closures()->create($data);

        return response()->json(['data' => [
            'id' => $closure->id, 'date' => $data['date'], 'reason' => $closure->reason,
        ]], 201);
    }

    public function deleteClosure(Request $request, int $closure): Response
    {
        $this->salon($request)->closures()->findOrFail($closure)->delete();

        return response()->noContent();
    }
}
