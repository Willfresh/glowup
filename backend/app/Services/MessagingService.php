<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\Message;
use App\Models\Product;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\NewMessage;
use App\Support\Media;
use App\Support\Thumbs;
use Carbon\CarbonImmutable;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

/**
 * Messagerie cliente ↔ salon (CONCEPTION §16 et §20). Les contrôleurs côté cliente et
 * côté salon partagent ces règles ; seuls les droits d'accès diffèrent.
 */
class MessagingService
{
    public const MAX_LENGTH = 1000;

    /** Créneau proposé par le salon : au plus 60 jours à l'avance (H4). */
    public const SLOT_MAX_DAYS = 60;

    /** Une absence automatique au plus toutes les 12 h par conversation (H5). */
    public const AWAY_EVERY_HOURS = 12;

    /** Règles de validation communes à l'envoi (texte, photo, cartes). */
    public static function rules(): array
    {
        return [
            'body' => ['nullable', 'string'],
            'booking' => ['nullable', 'string', 'max:16'],
            'image' => ['nullable', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120'], // H1
            'service_id' => ['nullable', 'integer'],
            'product_id' => ['nullable', 'integer'],
            'slot_at' => ['nullable', 'date'],
        ];
    }

    /**
     * Envoie un message (texte brut, C3/C6 ; photo, carte ou créneau, §20) et prévient l'autre côté.
     *
     * @param  array{body?: ?string, booking?: ?string, image?: ?UploadedFile, service_id?: ?int, product_id?: ?int, slot_at?: ?string}  $input
     */
    public function send(Conversation $conversation, User $sender, string $side, array $input): Message
    {
        $body = trim((string) ($input['body'] ?? ''));
        if (mb_strlen($body) > self::MAX_LENGTH) {
            throw ValidationException::withMessages(['body' => 'Écrivez un message de 1 000 caractères au plus.']);
        }
        $image = $input['image'] ?? null;
        $service = $this->service($conversation, $input['service_id'] ?? null);
        $product = $this->product($conversation, $input['product_id'] ?? null);
        $slotAt = $side === 'salon' && $service && ! empty($input['slot_at']) ? $this->slot($input['slot_at']) : null;
        if ($body === '' && ! $image && ! $service && ! $product) {
            throw ValidationException::withMessages(['body' => 'Écrivez un message, ou joignez une photo.']);
        }
        $bookingId = $this->bookingId($conversation, $input['booking'] ?? null);

        $kind = match (true) {
            $slotAt !== null => 'slot',
            $service !== null => 'service',
            $product !== null => 'product',
            $image !== null => 'photo',
            default => 'text',
        };
        $photo = $image ? $this->storePhoto($conversation, $image) : null;

        $message = DB::transaction(function () use ($conversation, $sender, $side, $body, $bookingId, $kind, $photo, $service, $product, $slotAt) {
            $message = $conversation->messages()->create([
                'sender_id' => $sender->id, 'side' => $side, 'kind' => $kind, 'body' => $body === '' ? null : $body,
                'photo' => $photo, 'booking_id' => $bookingId, 'service_id' => $service?->id, 'product_id' => $product?->id,
                'slot_at' => $slotAt, 'created_at' => now(),
            ]);
            // L'auteur a forcément lu tout ce qui précède ; un message reçu désarchive pour l'autre côté.
            $conversation->forceFill([
                'last_message_at' => $message->created_at,
                $side === 'client' ? 'client_read_id' : 'salon_read_id' => $message->id,
                $side === 'client' ? 'salon_archived_at' : 'client_archived_at' => null,
            ])->save();

            return $message;
        });

        $muted = $side === 'client' ? $conversation->salon_muted : $conversation->client_muted;
        if (! $muted) { // H6 : la sourdine coupe la notification, pas les non-lus
            $recipient = $side === 'client' ? $conversation->salon->owner : $conversation->client;
            $recipient?->notify(new NewMessage($message));
        }
        if ($side === 'client') {
            $this->maybeAwayMessage($conversation);
        }

        return $message;
    }

    /** H5 : la cliente écrit alors que le salon est fermé → une réponse automatique, sans notification. */
    private function maybeAwayMessage(Conversation $conversation): void
    {
        $salon = $conversation->salon;
        if (! $salon->owner || self::isOpenNow($salon)) {
            return;
        }
        if ($conversation->auto_replied_at && $conversation->auto_replied_at->gt(now()->subHours(self::AWAY_EVERY_HOURS))) {
            return;
        }
        $conversation->messages()->create([
            'sender_id' => $salon->user_id, 'side' => 'salon', 'kind' => 'auto',
            'body' => $salon->away_message ?: Salon::DEFAULT_AWAY_MESSAGE, 'created_at' => now(),
        ]);
        $conversation->forceFill(['auto_replied_at' => now(), 'last_message_at' => now()])->save();
    }

    /** Le salon est-il ouvert en ce moment ? Un salon sans horaires n'est jamais « fermé » (pas d'absence automatique). */
    public static function isOpenNow(Salon $salon): bool
    {
        $now = CarbonImmutable::now(config('glowup.timezone'));
        $hours = $salon->openingHours()->get();
        if ($hours->isEmpty()) {
            return true;
        }
        if ($salon->closures()->where('date', $now->toDateString())->exists()) {
            return false;
        }
        $time = $now->format('H:i');

        return $hours->where('weekday', $now->dayOfWeekIso)
            ->contains(fn ($h) => substr($h->opens_at, 0, 5) <= $time && $time < substr($h->closes_at, 0, 5));
    }

    /** H3 : une prestation active du salon de la conversation. */
    private function service(Conversation $conversation, mixed $id): ?Service
    {
        if (! $id) {
            return null;
        }

        return Service::where('salon_id', $conversation->salon_id)->where('is_active', true)->find($id)
            ?? throw ValidationException::withMessages(['service_id' => 'Prestation introuvable dans ce salon.']);
    }

    /** H3 : un article visible du salon de la conversation. */
    private function product(Conversation $conversation, mixed $id): ?Product
    {
        if (! $id) {
            return null;
        }

        return Product::where('salon_id', $conversation->salon_id)->where('is_active', true)->find($id)
            ?? throw ValidationException::withMessages(['product_id' => 'Article introuvable dans ce salon.']);
    }

    /** H4 : un créneau dans le futur, à moins de 60 jours. La réservation revérifie la disponibilité. */
    private function slot(string $value): CarbonImmutable
    {
        $at = CarbonImmutable::parse($value)->utc();
        if ($at->lte(now()) || $at->gt(now()->addDays(self::SLOT_MAX_DAYS))) {
            throw ValidationException::withMessages(['slot_at' => 'Proposez un créneau à venir, dans les 60 prochains jours.']);
        }

        return $at;
    }

    private function bookingId(Conversation $conversation, ?string $reference): ?int
    {
        if (! $reference) {
            return null;
        }
        // Seul un RDV de cette cliente dans ce salon peut être cité.
        $id = Booking::where('reference', $reference)->where('user_id', $conversation->user_id)
            ->where('salon_id', $conversation->salon_id)->value('id');

        return $id ?? throw ValidationException::withMessages(['booking' => 'Rendez-vous introuvable dans cette conversation.']);
    }

    /** H2 : nom aléatoire non devinable, vignette réencodée. */
    private function storePhoto(Conversation $conversation, UploadedFile $file): string
    {
        $path = $file->storeAs('messages/'.$conversation->id, Str::random(32).'.'.($file->guessExtension() ?? 'jpg'), 'public');
        Thumbs::make($path);

        return $path;
    }

    /** Modération (M1) : le message retiré perd aussi sa photo. */
    public static function deletePhoto(Message $message): void
    {
        if ($message->photo) {
            Storage::disk('public')->delete([$message->photo, Thumbs::pathFor($message->photo)]);
            $message->forceFill(['photo' => null])->save();
        }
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

    public function archive(Conversation $conversation, string $side, bool $archived): void
    {
        $conversation->forceFill([$side.'_archived_at' => $archived ? now() : null])->save();
    }

    public function mute(Conversation $conversation, string $side, bool $muted): void
    {
        $conversation->forceFill([$side.'_muted' => $muted])->save();
    }

    /**
     * Délai de réponse habituel (médiane, en minutes) sur 60 jours : entre un message de
     * la cliente et la réponse suivante du salon. Null tant qu'il y a moins de 3 réponses.
     */
    public static function responseMinutes(Salon $salon): ?int
    {
        return Cache::remember("salon:{$salon->id}:response-minutes", now()->addHours(6), function () use ($salon) {
            $messages = Message::query()
                ->whereIn('conversation_id', Conversation::where('salon_id', $salon->id)->select('id'))
                ->where('kind', '!=', 'auto')->where('created_at', '>=', now()->subDays(60))
                ->orderBy('conversation_id')->orderBy('id')->get(['conversation_id', 'side', 'created_at']);
            $delays = [];
            $waitingSince = [];
            foreach ($messages as $m) {
                if ($m->side === 'client') {
                    $waitingSince[$m->conversation_id] ??= $m->created_at;
                } elseif (isset($waitingSince[$m->conversation_id])) {
                    $delays[] = (int) round($waitingSince[$m->conversation_id]->diffInMinutes($m->created_at, true));
                    unset($waitingSince[$m->conversation_id]);
                }
            }
            if (count($delays) < 3) {
                return null;
            }
            sort($delays);

            return $delays[intdiv(count($delays), 2)];
        });
    }

    /** La cliente a-t-elle (eu) un rendez-vous dans ce salon ? Alors le salon voit qui elle est (C5). */
    public static function isKnownClient(Conversation $conversation): bool
    {
        return Booking::where('user_id', $conversation->user_id)->where('salon_id', $conversation->salon_id)
            ->whereIn('status', ['confirmed', 'completed', 'no_show', 'cancelled'])->exists();
    }

    /** Aperçu d'un message dans la liste des conversations. */
    private static function preview(Message $m): string
    {
        if ($m->hidden_at) {
            return 'Message retiré par la modération.';
        }
        if ($m->body) {
            return mb_strimwidth($m->body, 0, 120, '…');
        }

        return match ($m->kind) {
            'photo' => 'Photo',
            'service' => 'Prestation : '.($m->service->name ?? ''),
            'product' => 'Article : '.($m->product->name ?? ''),
            'slot' => 'Créneau proposé',
            default => '',
        };
    }

    /** @return array<string, mixed> */
    public function messageRow(Message $m, string $viewerSide, int $otherReadId = 0): array
    {
        $hidden = $m->hidden_at !== null;
        $mine = $m->side === $viewerSide;

        return [
            'id' => $m->id,
            'kind' => $m->kind ?? 'text',
            // M1 : un message retiré par la modération n'est plus lisible.
            'body' => $hidden ? 'Message retiré par la modération.' : $m->body,
            'photo' => $hidden ? null : Media::url($m->photo),
            'photo_thumb' => $hidden ? null : Thumbs::url($m->photo),
            'hidden' => $hidden,
            'reported' => $m->reported_at !== null,
            'side' => $m->side,
            'mine' => $mine,
            'read' => $mine && $m->id <= $otherReadId,
            'booking' => $m->booking?->reference,
            'service' => ! $hidden && $m->service ? [
                'id' => $m->service->id, 'name' => $m->service->name, 'price' => $m->service->price,
                'duration_min' => $m->service->duration_min, 'image' => Thumbs::url($m->service->image),
            ] : null,
            'product' => ! $hidden && $m->product ? [
                'id' => $m->product->id, 'name' => $m->product->name, 'price' => $m->product->price,
                'photo' => Thumbs::url($m->product->photo), 'in_stock' => (bool) $m->product->in_stock,
            ] : null,
            'slot' => ! $hidden && $m->slot_at && $m->service_id ? [
                'service_id' => $m->service_id, 'starts_at' => $m->slot_at->toIso8601ZuluString(),
            ] : null,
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
                'body' => self::preview($last),
                'kind' => $last->kind ?? 'text',
                'mine' => $last->side === $viewerSide,
                'created_at' => $last->created_at->toIso8601ZuluString(),
            ] : null,
            'unread' => $c->unreadFor($viewerSide),
            'archived' => $c->{$viewerSide.'_archived_at'} !== null,
            'muted' => (bool) $c->{$viewerSide.'_muted'},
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
                'photo' => Media::url($c->client->photo),
            ];
        }

        return $row;
    }
}
