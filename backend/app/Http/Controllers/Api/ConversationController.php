<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Conversation;
use App\Models\Salon;
use App\Services\MessagingService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;

/** Messagerie, côté cliente (CONCEPTION §16). */
class ConversationController extends Controller
{
    private const SIDE = 'client';

    public function __construct(private MessagingService $messaging) {}

    public function index(Request $request): JsonResponse
    {
        $list = Conversation::with(['salon', 'lastMessage.service', 'lastMessage.product'])
            ->where('user_id', $request->user()->id)->whereNotNull('last_message_at')
            ->when($request->boolean('archived'), fn ($q) => $q->whereNotNull('client_archived_at'), fn ($q) => $q->whereNull('client_archived_at'))
            ->orderByDesc('last_message_at')->limit(100)->get();

        return response()->json(['data' => $list->map(fn ($c) => $this->messaging->conversationRow($c, self::SIDE))->values()]);
    }

    public function unreadCount(Request $request): JsonResponse
    {
        $count = Conversation::where('user_id', $request->user()->id)->get()->sum(fn ($c) => $c->unreadFor(self::SIDE));

        return response()->json(['data' => ['count' => $count]]);
    }

    /** Ouvre (ou retrouve) la conversation avec un salon visible (C4). */
    public function open(Request $request, Salon $salon): JsonResponse
    {
        abort_unless($salon->status === 'approved', 404);
        abort_if($salon->user_id === $request->user()->id, 403, 'Vous ne pouvez pas écrire à votre propre salon.');
        $c = Conversation::firstOrCreate(['user_id' => $request->user()->id, 'salon_id' => $salon->id]);

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'lastMessage']), self::SIDE)]);
    }

    public function messages(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $after = (int) $request->query('after', 0);
        $messages = $c->messages()->with(['booking:id,reference', 'service', 'product'])->where('id', '>', $after)->orderBy('id')->limit(200)->get();
        $otherRead = (int) $c->salon_read_id;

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
        unset($data['slot_at']); // seul le salon propose un créneau
        $m = $this->messaging->send($c->load('salon.owner'), $request->user(), self::SIDE, $data);

        return response()->json(['data' => $this->messaging->messageRow($m->load(['booking', 'service', 'product']), self::SIDE, (int) $c->salon_read_id)], 201);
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

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'lastMessage']), self::SIDE)]);
    }

    public function mute(Request $request, int $conversation): JsonResponse
    {
        $c = $this->own($request, $conversation);
        $this->messaging->mute($c, self::SIDE, $request->boolean('muted', true));

        return response()->json(['data' => $this->messaging->conversationRow($c->load(['salon', 'lastMessage']), self::SIDE)]);
    }

    /** C1 : seulement ses propres conversations ; sinon 404. */
    private function own(Request $request, int $id): Conversation
    {
        return Conversation::where('user_id', $request->user()->id)->findOrFail($id);
    }
}
