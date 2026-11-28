<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Models\AdminLog;
use App\Models\Review;
use App\Services\ReviewService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** Modération des avis (V4, V5) : chaque décision recalcule la note et est journalisée. */
class ReviewModerationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $data = $request->validate(['status' => ['nullable', 'in:reported,visible,hidden']]);

        $reviews = Review::with(['user:id,name,phone', 'salon:id,name,slug', 'booking.service:id,name'])
            ->when(($data['status'] ?? 'reported') === 'reported', fn ($q) => $q->whereNotNull('reported_at')->where('status', 'visible'))
            ->when(in_array($data['status'] ?? null, ['visible', 'hidden'], true), fn ($q) => $q->where('status', $data['status']))
            ->orderByDesc('reported_at')->latest()->limit(100)->get();

        return response()->json(['data' => $reviews->map(fn (Review $r) => $this->row($r))->values()]);
    }

    public function hide(Request $request, Review $review, ReviewService $service): JsonResponse
    {
        $reason = $request->validate(['reason' => ['required', 'string', 'min:5', 'max:255']])['reason'];

        $review->forceFill(['status' => 'hidden', 'moderation_reason' => $reason, 'reported_at' => null])->save();
        $service->recalculate($review->salon);
        AdminLog::record($request->user(), 'review.hide', 'review', $review->id, ['reason' => $reason, 'salon' => $review->salon?->name]);

        return response()->json(['data' => $this->row($review->fresh(['user', 'salon', 'booking.service']))]);
    }

    public function restore(Request $request, Review $review, ReviewService $service): JsonResponse
    {
        $review->forceFill(['status' => 'visible', 'moderation_reason' => null])->save();
        $service->recalculate($review->salon);
        AdminLog::record($request->user(), 'review.restore', 'review', $review->id);

        return response()->json(['data' => $this->row($review->fresh(['user', 'salon', 'booking.service']))]);
    }

    /** Signalement infondé : l'avis reste en ligne. */
    public function dismiss(Request $request, Review $review): JsonResponse
    {
        $review->forceFill(['reported_at' => null, 'report_reason' => null, 'reported_by' => null])->save();
        AdminLog::record($request->user(), 'review.dismiss', 'review', $review->id);

        return response()->json(['data' => $this->row($review->fresh(['user', 'salon', 'booking.service']))]);
    }

    private function row(Review $r): array
    {
        return [
            'id' => $r->id,
            'rating' => $r->rating,
            'comment' => $r->comment,
            'status' => $r->status,
            'author' => ['name' => $r->user?->name, 'phone' => $r->user?->phone],
            'salon' => ['name' => $r->salon?->name, 'slug' => $r->salon?->slug],
            'service' => $r->booking?->service?->name,
            'reply' => $r->salon_reply,
            'reported_at' => $r->reported_at?->toIso8601ZuluString(),
            'report_reason' => $r->report_reason,
            'moderation_reason' => $r->moderation_reason,
            'created_at' => $r->created_at?->toIso8601ZuluString(),
        ];
    }
}
