<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\SalonResource;
use App\Models\Salon;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class FavoriteController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $salons = $request->user()->favorites()->visible()
            ->withMin(['services as price_from' => fn ($q) => $q->where('is_active', true)], 'price')
            ->orderByPivot('created_at', 'desc')
            ->get();

        return SalonResource::collection($salons);
    }

    public function store(Request $request, Salon $salon): Response
    {
        abort_unless($salon->status === 'approved', 404);
        $request->user()->favorites()->syncWithoutDetaching([$salon->id]);

        return response()->noContent();
    }

    public function destroy(Request $request, Salon $salon): Response
    {
        $request->user()->favorites()->detach($salon->id);

        return response()->noContent();
    }
}
