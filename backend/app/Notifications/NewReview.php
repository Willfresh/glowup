<?php

namespace App\Notifications;

use App\Models\Review;
use App\Services\ReviewService;

/** Salon : une cliente a laissé un avis. */
class NewReview extends GlowNotification
{
    public function category(): ?string
    {
        return 'reviews';
    }

    public function __construct(public Review $review)
    {
        $this->sendAfterCommit();
    }

    public function type(): string
    {
        return 'review.new';
    }

    public function title(object $notifiable): string
    {
        return sprintf('Nouvel avis : %d/5', $this->review->rating);
    }

    public function body(object $notifiable): string
    {
        $comment = $this->review->comment ? ' « '.mb_strimwidth($this->review->comment, 0, 120, '…').' »' : '';

        return ReviewService::displayName($this->review->user?->name).' a noté votre salon '.$this->review->rating.'/5.'.$comment;
    }

    public function link(): ?string
    {
        return '/pro/reviews';
    }
}
