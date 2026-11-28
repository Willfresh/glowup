<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ReviewResource;
use App\Notifications\ReviewReplied;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** Avis reçus par MON salon ; le salon répond, il ne supprime pas (V4). */
class ReviewController extends ProController
{
    public function index(Request $request): AnonymousResourceCollection
    {
        return ReviewResource::collection(
            $this->salon($request)->reviews()->where('status', 'visible')
                ->with(['user:id,name', 'booking.service:id,name'])->latest()->limit(100)->get()
        );
    }

    public function reply(Request $request, int $review): ReviewResource
    {
        $data = $request->validate(['reply' => ['required', 'string', 'min:2', 'max:1000']]);
        $item = $this->salon($request)->reviews()->where('status', 'visible')->findOrFail($review);

        $first = $item->salon_reply === null;
        $item->forceFill(['salon_reply' => trim($data['reply']), 'replied_at' => now()])->save();
        if ($first) {
            $item->user?->notify(new ReviewReplied($item));
        }

        return new ReviewResource($item->load(['user', 'booking.service']));
    }
}
