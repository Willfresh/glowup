<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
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
        return $this->closeAfterStart($booking, 'completed');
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

    private function markCancelled(Booking $booking, ?string $reason, string $by): Booking
    {
        $booking->forceFill([
            'status' => 'cancelled',
            'cancelled_at' => now(),
            'cancelled_by' => $by,
            'cancel_reason' => $reason,
            // Remboursement à traiter (manuel au MVP, voir Q2) si déjà payé.
            'payment_status' => $booking->payment_status === 'paid' ? 'refund_due' : $booking->payment_status,
        ])->save();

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
