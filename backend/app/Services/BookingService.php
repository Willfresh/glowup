<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\BookingCancelledByClient;
use App\Notifications\BookingCancelledBySalon;
use App\Notifications\BookingReminder;
use App\Notifications\ReviewRequest;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Symfony\Component\HttpKernel\Exception\HttpException;

/**
 * Création et annulation des réservations.
 *
 * R1 (double réservation) : dans une transaction, on verrouille la ligne du
 * salon (`lockForUpdate`, effectif sous MySQL ; SQLite sérialise déjà les
 * écritures) puis on recalcule les créneaux libres avant d'insérer. Deux
 * demandes simultanées pour le même créneau passent donc l'une après l'autre,
 * et la seconde voit la première.
 */
class BookingService
{
    public function __construct(private SlotService $slots) {}

    public function create(User $user, Salon $salon, Service $service, CarbonImmutable $startsAt): Booking
    {
        abort_if($salon->user_id === $user->id, 403, 'Vous ne pouvez pas réserver dans votre propre salon.');

        $pending = Booking::where('user_id', $user->id)
            ->where('status', 'pending_payment')->where('expires_at', '>', now())->count();
        abort_if($pending >= config('glowup.max_pending_per_user'), 429,
            'Vous avez déjà des réservations en attente de paiement. Réglez-les ou annulez-les d\'abord.');

        return DB::transaction(function () use ($user, $salon, $service, $startsAt) {
            Salon::whereKey($salon->id)->lockForUpdate()->first();

            $local = $startsAt->setTimezone(config('glowup.timezone'));
            $free = collect($this->slots->forDate($salon, $service, $local->toDateString()))
                ->pluck('starts_at');

            if (! $free->contains($startsAt->utc()->toIso8601ZuluString())) {
                throw new HttpException(409, 'Ce créneau n\'est plus disponible. Choisissez-en un autre.');
            }

            return Booking::forceCreate([
                'reference' => $this->newReference(),
                'user_id' => $user->id,
                'salon_id' => $salon->id,
                'service_id' => $service->id,
                'starts_at' => $startsAt->utc(),
                'ends_at' => $startsAt->utc()->addMinutes($service->duration_min),
                'price' => $service->price,
                'status' => 'pending_payment',
                'payment_status' => 'unpaid',
                'expires_at' => now()->addMinutes((int) config('glowup.payment_hold')),
            ]);
        });
    }

    /** Annulation par le client (Q4 : gratuite jusqu'à N heures avant). */
    public function cancelByClient(Booking $booking, ?string $reason): Booking
    {
        if ($booking->status === 'pending_payment') {
            return $this->markCancelled($booking, $reason, 'client');
        }

        abort_unless($booking->status === 'confirmed', 409, 'Cette réservation ne peut plus être annulée.');

        $limit = $booking->starts_at->copy()->subHours((int) config('glowup.free_cancellation_hours'));
        if (now()->greaterThan($limit)) {
            abort(422, sprintf(
                'L\'annulation en ligne n\'est possible que jusqu\'à %d h avant le rendez-vous. Contactez le salon.',
                config('glowup.free_cancellation_hours'),
            ));
        }

        return $this->markCancelled($booking, $reason, 'client');
    }

    /**
     * Annulation par le salon : possible à tout moment avant le RDV, motif
     * obligatoire ; le client est remboursé s'il avait payé.
     */
    public function cancelBySalon(Booking $booking, string $reason): Booking
    {
        abort_unless(in_array($booking->status, ['pending_payment', 'confirmed'], true), 409,
            'Ce rendez-vous ne peut plus être annulé.');
        abort_unless($booking->starts_at->isFuture(), 409,
            'Le rendez-vous a déjà commencé : marquez-le terminé ou absent.');

        return $this->markCancelled($booking, $reason, 'salon');
    }

    /** RDV honoré (S6 : pas avant l'heure, sinon on ouvrirait l'avis à tort). */
    public function complete(Booking $booking): Booking
    {
        $booking = $this->closeAfterStart($booking, 'completed');
        // Le RDV est honoré : on invite la cliente à laisser son avis.
        $booking->user?->notify(new ReviewRequest($booking));

        return $booking;
    }

    /** Client absent. */
    public function markNoShow(Booking $booking): Booking
    {
        return $this->closeAfterStart($booking, 'no_show');
    }

    private function closeAfterStart(Booking $booking, string $status): Booking
    {
        abort_unless($booking->status === 'confirmed', 409, 'Seul un rendez-vous confirmé peut être clôturé.');
        abort_if($booking->starts_at->isFuture(), 409, 'Le rendez-vous n\'a pas encore commencé.');

        $booking->forceFill(['status' => $status])->save();

        return $booking;
    }

    /** Libère les créneaux des réservations impayées dont le délai est dépassé (R2). */
    public function expireUnpaid(): int
    {
        return Booking::where('status', 'pending_payment')
            ->where('expires_at', '<=', now())
            ->update(['status' => 'expired', 'updated_at' => now()]);
    }

    /**
     * Rappels 24 h et 2 h avant (commande `bookings:remind`).
     *
     * N1 : chaque rappel est d'abord « réservé » par une mise à jour atomique
     * (`... WHERE reminded_x_at IS NULL`) ; seul le processus qui l'obtient envoie.
     * N2 : uniquement les RDV confirmés, et pris avant l'échéance du rappel.
     *
     * @return int nombre de rappels envoyés
     */
    public function sendReminders(): int
    {
        $sent = 0;
        $now = now();
        foreach (['24h' => 24 * 60, '2h' => 120] as $kind => $minutes) {
            $column = "reminded_{$kind}_at";
            $due = Booking::with(['user', 'salon', 'service'])
                ->where('status', 'confirmed')
                ->whereNull($column)
                ->where('starts_at', '>', $now)
                ->where('starts_at', '<=', $now->copy()->addMinutes($minutes))
                ->get();

            foreach ($due as $booking) {
                // Réservé après l'échéance du rappel (ex. « demain » réservé il y a 10 min) : rien.
                $tooLate = $booking->created_at->greaterThan($booking->starts_at->copy()->subMinutes($minutes));
                // Le rappel 24 h n'a plus de sens s'il ne reste que 2 h : le rappel 2 h prend le relais.
                $superseded = $kind === '24h' && $booking->starts_at->lessThanOrEqualTo($now->copy()->addMinutes(120));

                $claimed = Booking::whereKey($booking->id)->whereNull($column)->update([$column => $now]);
                if ($claimed === 0 || $tooLate || $superseded) {
                    continue;
                }
                $booking->user?->notify(new BookingReminder($booking, $kind));
                $sent++;
            }
        }

        return $sent;
    }

    private function markCancelled(Booking $booking, ?string $reason, string $by): Booking
    {
        $wasUnpaid = $booking->status === 'pending_payment';
        $booking->forceFill([
            'status' => 'cancelled',
            'cancelled_at' => now(),
            'cancelled_by' => $by,
            'cancel_reason' => $reason,
            // Remboursement à traiter (manuel au MVP, voir Q2) si déjà payé.
            'payment_status' => $booking->payment_status === 'paid' ? 'refund_due' : $booking->payment_status,
        ])->save();

        // Prévenir l'autre partie. Une réservation jamais payée ne concernait pas encore le salon.
        if ($by === 'salon') {
            $booking->user->notify(new BookingCancelledBySalon($booking));
        } elseif (! $wasUnpaid) {
            $booking->salon->owner->notify(new BookingCancelledByClient($booking));
        }

        return $booking;
    }

    private function newReference(): string
    {
        do {
            $ref = 'GU'.Str::upper(Str::random(6));
        } while (! preg_match('/^GU[A-Z0-9]{6}$/', $ref) || Booking::where('reference', $ref)->exists());

        return $ref;
    }
}
