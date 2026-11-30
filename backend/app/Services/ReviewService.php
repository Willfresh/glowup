<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Review;
use App\Models\Salon;
use App\Models\User;
use App\Notifications\NewReview;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Avis clients.
 * V1 : seulement un RDV honoré ; V2 : un seul avis par RDV ; V7 : 30 jours.
 * V3 : la note du salon est toujours recalculée à partir des avis visibles.
 */
class ReviewService
{
    public const WINDOW_DAYS = 30;

    /** Raison pour laquelle ce RDV ne peut pas (ou plus) être noté, `null` s'il peut l'être. */
    public function blocker(Booking $booking): ?string
    {
        if ($booking->status !== 'completed') {
            return 'Vous pourrez donner votre avis une fois le rendez-vous honoré.';
        }
        if ($booking->starts_at->copy()->addDays(self::WINDOW_DAYS)->isPast()) {
            return 'Le délai de '.self::WINDOW_DAYS.' jours pour donner votre avis est dépassé.';
        }

        return null;
    }

    public function create(User $user, Booking $booking, int $rating, ?string $comment): Review
    {
        abort_if(($reason = $this->blocker($booking)) !== null, 422, $reason);

        $review = DB::transaction(function () use ($user, $booking, $rating, $comment) {
            abort_if(Review::where('booking_id', $booking->id)->lockForUpdate()->exists(), 409, 'Vous avez déjà donné votre avis sur ce rendez-vous.');

            $review = Review::forceCreate([
                'booking_id' => $booking->id,
                'user_id' => $user->id,
                'salon_id' => $booking->salon_id,
                'rating' => $rating,
                'comment' => $comment !== null && trim($comment) !== '' ? trim($comment) : null,
                'status' => 'visible',
            ]);
            $this->recalculate($booking->salon);

            return $review;
        });

        $booking->salon->owner?->notify(new NewReview($review));

        return $review;
    }

    /** Note moyenne et nombre d'avis du salon, d'après les avis visibles uniquement. */
    public function recalculate(Salon $salon): void
    {
        $stats = Review::where('salon_id', $salon->id)->where('status', 'visible')
            ->selectRaw('COUNT(*) as n, AVG(rating) as avg')->first();

        $salon->forceFill([
            'rating_count' => (int) $stats->n,
            'rating_avg' => $stats->n ? round((float) $stats->avg, 2) : 0,
        ])->save();
    }

    /** « Ama Mensah » → « Ama M. » (V6). */
    public static function displayName(?string $name): string
    {
        if ($name === User::DELETED_NAME) {
            return $name; // compte supprimé : pas d'initiale fantaisiste
        }
        $parts = preg_split('/\s+/', trim((string) $name)) ?: [];
        if ($parts === [] || $parts[0] === '') {
            return 'Client GlowUp';
        }
        $first = $parts[0];
        $last = count($parts) > 1 ? ' '.Str::upper(Str::substr(end($parts), 0, 1)).'.' : '';

        return $first.$last;
    }
}
