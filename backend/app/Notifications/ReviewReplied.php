<?php

namespace App\Notifications;

use App\Models\Review;

/** Client : le salon a répondu à son avis. */
class ReviewReplied extends GlowNotification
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
        return 'review.replied';
    }

    public function title(object $notifiable): string
    {
        return "{$this->review->salon?->name} a répondu à votre avis";
    }

    public function body(object $notifiable): string
    {
        return '« '.mb_strimwidth((string) $this->review->salon_reply, 0, 160, '…').' »';
    }

    public function link(): ?string
    {
        return $this->review->salon ? '/salon/'.$this->review->salon->slug : null;
    }
}
