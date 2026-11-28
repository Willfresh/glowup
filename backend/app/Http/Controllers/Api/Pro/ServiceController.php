<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProServiceResource;
use App\Models\Booking;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;

class ServiceController extends ProController
{
    public function index(Request $request): AnonymousResourceCollection
    {
        return ProServiceResource::collection(
            $this->salon($request)->services()->orderByDesc('is_active')->orderBy('name')->get()
        );
    }

    public function store(Request $request): JsonResponse
    {
        $service = $this->salon($request)->services()->create($this->validated($request, true));

        return (new ProServiceResource($service->refresh()))->response()->setStatusCode(201);
    }

    /** S4 : changer le prix ne touche pas les RDV existants (prix figé dans `bookings`). */
    public function update(Request $request, int $service): ProServiceResource
    {
        $item = $this->salon($request)->services()->findOrFail($service);
        $item->update($this->validated($request, false));

        return new ProServiceResource($item);
    }

    /** S5 : une prestation déjà réservée se masque, elle ne se supprime pas. */
    public function destroy(Request $request, int $service): Response
    {
        $item = $this->salon($request)->services()->findOrFail($service);
        abort_if(Booking::where('service_id', $item->id)->exists(), 409,
            'Cette prestation a déjà été réservée : masquez-la plutôt que de la supprimer.');
        $item->delete();

        return response()->noContent();
    }

    private function validated(Request $request, bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';

        return $request->validate([
            'name' => [$req, 'string', 'min:2', 'max:120'],
            'price' => [$req, 'integer', 'min:100', 'max:5000000'],
            // Multiple du pas des créneaux (15 min), 8 h maximum.
            'duration_min' => [$req, 'integer', 'min:15', 'max:480', 'multiple_of:15'],
            'category_id' => ['sometimes', 'nullable', 'integer', 'exists:categories,id'],
            'description' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'is_active' => ['sometimes', 'boolean'],
        ]);
    }
}
