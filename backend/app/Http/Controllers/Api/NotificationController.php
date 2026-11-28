<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DeviceToken;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Notifications\DatabaseNotification;

/** Centre de notifications du compte connecté et appareils pour le push (N6, N7). */
class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();
        $items = $user->notifications()->latest()->limit(50)->get();

        return response()->json([
            'data' => $items->map(fn (DatabaseNotification $n) => [
                'id' => $n->id,
                'type' => $n->data['type'] ?? null,
                'title' => $n->data['title'] ?? '',
                'body' => $n->data['body'] ?? '',
                'link' => $n->data['link'] ?? null,
                'read_at' => $n->read_at?->toIso8601ZuluString(),
                'created_at' => $n->created_at?->toIso8601ZuluString(),
            ])->values(),
            'meta' => ['unread' => $user->unreadNotifications()->count()],
        ]);
    }

    /** Marque comme lues : toutes, ou celles listées dans `ids`. */
    public function read(Request $request): JsonResponse
    {
        $data = $request->validate(['ids' => ['nullable', 'array', 'max:100'], 'ids.*' => ['string']]);
        $user = $request->user();

        $user->unreadNotifications()
            ->when($data['ids'] ?? null, fn ($q, $ids) => $q->whereIn('id', $ids))
            ->update(['read_at' => now()]);

        return response()->json(['meta' => ['unread' => $user->unreadNotifications()->count()]]);
    }

    /** Enregistre le jeton push de l'appareil ; un jeton n'appartient qu'au dernier compte connecté. */
    public function registerDevice(Request $request): Response
    {
        $data = $request->validate([
            'token' => ['required', 'string', 'max:512'],
            'platform' => ['nullable', 'in:android,ios,web'],
        ]);

        $device = DeviceToken::firstOrNew(['token' => $data['token']]);
        $device->user_id = $request->user()->id;
        $device->platform = $data['platform'] ?? 'android';
        $device->save();

        return response()->noContent();
    }

    public function removeDevice(Request $request): Response
    {
        $data = $request->validate(['token' => ['required', 'string', 'max:512']]);
        DeviceToken::where('token', $data['token'])->where('user_id', $request->user()->id)->delete();

        return response()->noContent();
    }
}
