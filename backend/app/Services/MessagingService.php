<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\User;
use App\Notifications\NewMessage;
use App\Support\Thumbs;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Messagerie cliente ↔ salon (CONCEPTION §16). Les contrôleurs côté cliente et
 * côté salon partagent ces règles ; seuls les droits d'accès diffèrent.
 */
class MessagingService
{
    public const MAX_LENGTH = 1000;

    /** Envoie un message (texte brut, C3/C6) et prévient l'autre côté. */
    public function send(Conversation $conversation, User $sender, string $side, string $body, ?string $bookingRef): Message
    {
        $body = trim($body);
        if ($body === '' || mb_strlen($body) > self::MAX_LENGTH) {
            throw ValidationException::withMessages(['body' => 'Écrivez un message de 1 à '.self::MAX_LENGTH.' caractères.']);
        }
        $bookingId = null;
        if ($bookingRef) {
            // Seul un RDV de cette cliente dans ce salon peut être cité.
            $bookingId = Booking::where('reference', $bookingRef)->where('user_id', $conversation->user_id)
                ->where('salon_id', $conversation->salon_id)->value('id');
            if (! $bookingId) {
                throw ValidationException::withMessages(['booking' => 'Rendez-vous introuvable dans cette conversation.']);
            }
        }

        $message = DB::transaction(function () use ($conversation, $sender, $side, $body, $bookingId) {
            $message = $conversation->messages()->create([
                'sender_id' => $sender->id, 'side' => $side, 'body' => $body, 'booking_id' => $bookingId, 'created_at' => now(),
            ]);
            // L'auteur a forcément lu tout ce qui précède.
            $conversation->forceFill([
                'last_message_at' => $message->created_at,
                $side === 'client' ? 'client_read_id' : 'salon_read_id' => $message->id,
            ])->save();

            return $message;
        });

        $recipient = $side === 'client' ? $conversation->salon->owner : $conversation->client;
        $recipient?->notify(new NewMessage($message));

        return $message;
    }

    /**
     * Signaler un message reçu (M1). Un seul signalement par message, jamais
     * sur ses propres messages (M2). Le message reste visible jusqu'à la décision.
     */
    public function report(Conversation $conversation, int $messageId, string $side, ?string $reason): Message
    {
        $message = $conversation->messages()->findOrFail($messageId);
        abort_if($message->side === $side, 403, 'Vous ne pouvez pas signaler votre propre message.');
        abort_if($message->reported_at !== null || $message->hidden_at !== null, 409, 'Ce message a déjà été signalé.');
        $message->forceFill(['reported_at' => now(), 'report_reason' => $reason])->save();

        return $message;
    }

    public function markRead(Conversation $conversation, string $side): void
    {
        $last = (int) $conversation->messages()->max('id');
        $conversation->forceFill([$side === 'client' ? 'client_read_id' : 'salon_read_id' => $last])->save();
    }

    /** La cliente a-t-elle (eu) un rendez-vous dans ce salon ? Alors le salon voit qui elle est (C5). */
    public static function isKnownClient(Conversation $conversation): bool
    {
        return Booking::where('user_id', $conversation->user_id)->where('salon_id', $conversation->salon_id)
            ->whereIn('status', ['confirmed', 'completed', 'no_show', 'cancelled'])->exists();
    }

    /** @return array<string, mixed> */
    public function messageRow(Message $m, string $viewerSide): array
    {
        return [
            'id' => $m->id,
            // M1 : un message retiré par la modération n'est plus lisible.
            'body' => $m->hidden_at ? 'Message retiré par la modération.' : $m->body,
            'hidden' => $m->hidden_at !== null,
            'reported' => $m->reported_at !== null,
            'side' => $m->side,
            'mine' => $m->side === $viewerSide,
            'booking' => $m->booking?->reference,
            'created_at' => $m->created_at->toIso8601ZuluString(),
        ];
    }

    /** @return array<string, mixed> */
    public function conversationRow(Conversation $c, string $viewerSide): array
    {
        $last = $c->lastMessage;
        $row = [
            'id' => $c->id,
            'last_message' => $last ? [
                'body' => $last->hidden_at ? 'Message retiré par la modération.' : mb_strimwidth($last->body, 0, 120, '…'),
                'mine' => $last->side === $viewerSide,
                'created_at' => $last->created_at->toIso8601ZuluString(),
            ] : null,
            'unread' => $c->unreadFor($viewerSide),
        ];
        if ($viewerSide === 'client') {
            $row['salon'] = [
                'slug' => $c->salon->slug, 'name' => $c->salon->name,
                'cover' => Thumbs::url($c->salon->cover), 'phone' => $c->salon->phone,
            ];
        } else {
            $known = self::isKnownClient($c);
            $row['client'] = [
                'id' => $c->user_id,
                'name' => $known ? $c->client->name : ReviewService::displayName($c->client->name),
                'phone' => $known ? $c->client->phone : null,
            ];
        }

        return $row;
    }
}
