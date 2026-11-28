<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ReviewResource;
use App\Models\Review;
use App\Models\Salon;
use App\Services\ReviewService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class ReviewController extends Controller
{
    /** Avis visibles d'un salon, les plus récents d'abord. */
    public function index(Salon $salon): AnonymousResourceCollection
    {
        abort_unless($salon->status === 'approved', 404);

        return ReviewResource::collection(
            $salon->reviews()->where('status', 'visible')->with(['user:id,name', 'booking.service:id,name'])
                ->latest()->paginate(20)
        );
    }

    /** Le client note un de SES rendez-vous honorés. */
    public function store(Request $request, string $reference, ReviewService $reviews): JsonResponse
    {
        $data = $request->validate([
            'rating' => ['required', 'integer', 'between:1,5'],
            'comment' => ['nullable', 'string', 'max:1000'],
        ]);
        $booking = $request->user()->bookings()->with('salon.owner')->where('reference', $reference)->firstOrFail();

        $review = $reviews->create($request->user(), $booking, $data['rating'], $data['comment'] ?? null);

        return (new ReviewResource($review->load(['user', 'booking.service'])))->response()->setStatusCode(201);
    }

    /** Signaler un avis (salon concerné ou utilisateur) : il reste visible jusqu'à la décision de l'admin (V4). */
    public function report(Request $request, Review $review): Response
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:5', 'max:255']], [
            'reason.required' => 'Expliquez pourquoi cet avis pose problème.',
        ]);
        abort_unless($review->status === 'visible', 404);

        $review->forceFill([
            'reported_at' => now(),
            'report_reason' => $data['reason'],
            'reported_by' => $request->user()->id,
        ])->save();

        return response()->noContent();
    }
}
