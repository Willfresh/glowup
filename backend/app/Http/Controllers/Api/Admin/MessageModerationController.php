<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\AdminLog;
use App\Models\Message;
use App\Services\MessagingService;
use App\Support\Media;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Modération des messages signalés (CONCEPTION §17, M1) : chaque décision est journalisée. */
class MessageModerationController extends Controller
{
    /** Messages signalés pas encore traités, les plus anciens d'abord. */
    public function index(): JsonResponse
    {
        $messages = Message::with(['sender:id,name,phone,role', 'conversation.salon:id,name,slug', 'conversation.client:id,name,phone'])
            ->whereNotNull('reported_at')->whereNull('hidden_at')
            ->orderBy('reported_at')->limit(100)->get();

        return response()->json(['data' => $messages->map(fn (Message $m) => $this->row($m))->values()]);
    }

    /** Message retiré : l'autre partie voit « Message retiré par la modération ». */
    public function hide(Request $request, Message $message): JsonResponse
    {
        $message->forceFill(['hidden_at' => now()])->save();
        MessagingService::deletePhoto($message); // H2 : la photo retirée disparaît aussi
        AdminLog::record($request->user(), 'message.hide', 'message', $message->id, array_filter(['reason' => $message->report_reason]));

        return response()->json(['data' => $this->row($message->fresh(['sender', 'conversation.salon', 'conversation.client']))]);
    }

    /** Signalement infondé : le message reste. */
    public function dismiss(Request $request, Message $message): JsonResponse
    {
        $message->forceFill(['reported_at' => null, 'report_reason' => null])->save();
        AdminLog::record($request->user(), 'message.dismiss', 'message', $message->id);

        return response()->json(['data' => $this->row($message->fresh(['sender', 'conversation.salon', 'conversation.client']))]);
    }

    /** @return array<string, mixed> */
    private function row(Message $m): array
    {
        $c = $m->conversation;

        return [
            'id' => $m->id,
            'body' => $m->body,
            'photo' => Media::url($m->photo),
            'created_at' => $m->created_at?->toIso8601ZuluString(),
            'reported_at' => $m->reported_at?->toIso8601ZuluString(),
            'report_reason' => $m->report_reason,
            'hidden' => $m->hidden_at !== null,
            'sender' => ['name' => $m->sender?->name, 'phone' => $m->sender?->phone, 'side' => $m->side],
            'salon' => ['name' => $c?->salon?->name, 'slug' => $c?->salon?->slug],
            'client' => ['name' => $c?->client?->name, 'phone' => $c?->client?->phone],
        ];
    }
}
