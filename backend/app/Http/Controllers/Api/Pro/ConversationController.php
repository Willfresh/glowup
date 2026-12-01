<?php

namespace App\Http\Controllers\Api\Pro;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\Salon;
use App\Services\MessagingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

/** Messagerie, côté salon : répondre, ou écrire à une cliente qui a réservé (C2). */
class ConversationController extends ProController
{
    private const SIDE = 'salon';

    public function __construct(private MessagingService $messaging) {}

    public function index(Request $request): JsonResponse
    {
        $list = Conversation::with(['salon', 'client', 'lastMessage.service', 'lastMessage.product'])
            ->where('salon_id', $this->salon($request)->id)->whereNotNull('last_message_at')
            ->when($request->boolean('archived'), fn ($q) => $q->whereNotNull('salon_archived_at'), fn ($q) => $q->whereNull('salon_archived_at'))
            ->orderByDesc('last_message_at')->limit(100)->get();

        return response()->json(['data' => $list->map(fn ($c) => $this->messaging->conversationRow($c, self::SIDE))->values()]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        $salon = $request->user()->salon;
        $count = $salon ? Conversation::where('salon_id', $salon->id)->get()->sum(fn ($c) => $c->unreadFor(self::SIDE)) : 0;

        return response()->json(['data' => ['count' => $count]]);
    }

    /** C2 : un salon n'ouvre pas de conversation avec une inconnue. */
    public function openForClient(): JsonResponse
    {
        abort(403, 'Vous pouvez écrire à une cliente depuis son rendez-vous, ou lui répondre.');
    }

    /** Écrire à la cliente d'un rendez-vous de ce salon. */
    public function openForBooking(Request $request, string $reference): JsonResponse
    {
        $salon = $this->salon($request);
        $booking = Booking::where('salon_id', $salon->id)->where('reference', $reference)->whereNotNull('user_id')->firstOrFail();
        $c = Conversation::firstOrCreate(['user_id' => $booking->user_id, 'salon_id' => $salon->id]);

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'client', 'lastMessage']), self::SIDE)]);
    }

    /** Écrire à la cliente d'une commande de la boutique (CONCEPTION §18). */
    public function openForOrder(Request $request, string $reference): JsonResponse
    {
        $salon = $this->salon($request);
        $order = $salon->orders()->where('reference', $reference)->firstOrFail();
        $c = Conversation::firstOrCreate(['user_id' => $order->user_id, 'salon_id' => $salon->id]);

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'client', 'lastMessage']), self::SIDE)]);
    }

    public function messages(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $after = (int) $request->query('after', 0);
        $messages = $c->messages()->with(['booking:id,reference', 'service', 'product'])->where('id', '>', $after)->orderBy('id')->limit(200)->get();
        $otherRead = (int) $c->client_read_id;

        return response()->json([
            'data' => $messages->map(fn ($m) => $this->messaging->messageRow($m, self::SIDE, $otherRead))->values(),
            'meta' => ['other_read_id' => $otherRead],
        ]);
    }

    public function send(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $data = $request->validate(MessagingService::rules());
        $data['image'] = $request->file('image');
        $m = $this->messaging->send($c->load(['salon', 'client']), $request->user(), self::SIDE, $data);

        return response()->json(['data' => $this->messaging->messageRow($m->load(['booking', 'service', 'product']), self::SIDE, (int) $c->client_read_id)], 201);
    }

    public function report(Request $request, int $conversation, int $message): JsonResponse
    {
        $data = $request->validate(['reason' => ['nullable', 'string', 'max:255']]);
        $m = $this->messaging->report($this->own($request, $conversation), $message, self::SIDE, $data['reason'] ?? null);

        return response()->json(['data' => $this->messaging->messageRow($m->load(['booking', 'service', 'product']), self::SIDE)]);
    }

    public function read(Request $request, int $conversation): Response
    {
        $this->messaging->markRead($this->own($request, $conversation), self::SIDE);

        return response()->noContent();
    }

    public function archive(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $this->messaging->archive($c, self::SIDE, $request->boolean('archived', true));

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'client', 'lastMessage']), self::SIDE)]);
    }

    public function mute(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $this->messaging->mute($c, self::SIDE, $request->boolean('muted', true));

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'client', 'lastMessage']), self::SIDE)]);
    }

    /** Réponses rapides du salon (§20) : les siennes, ou la liste par défaut. */
    public function quickReplies(Request $request): JsonResponse
    {
        return response()->json(['data' => $this->salon($request)->quick_replies ?? Salon::DEFAULT_QUICK_REPLIES]);
    }

    public function saveQuickReplies(Request $request): JsonResponse
    {
        $data = $request->validate([
            'replies' => ['present', 'array', 'max:10'],
            'replies.*' => ['required', 'string', 'max:200'],
        ]);
        $replies = array_values(array_filter(array_map(fn ($r) => trim((string) $r), $data['replies']), fn ($r) => $r !== ''));
        $this->salon($request)->forceFill(['quick_replies' => $replies])->save();

        return response()->json(['data' => $replies]);
    }

    private function own(Request $request, int $id): Conversation
    {
        return Conversation::where('salon_id', $this->salon($request)->id)->findOrFail($id);
    }
}
