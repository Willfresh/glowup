<?php

namespace App\Http\Controllers\Api\Pro;

use App\Http\Resources\ProductResource;
use App\Models\Product;
use App\Support\Thumbs;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Http\Response;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/** Articles de la boutique du salon (CONCEPTION §18). */
class ProductController extends ProController
{
    /** Au-delà, la boutique devient illisible sur téléphone. */
    private const MAX_PRODUCTS = 200;

    public function index(Request $request): AnonymousResourceCollection
    {
        return ProductResource::collection(
            $this->salon($request)->products()->orderByDesc('is_active')->orderBy('name')->get()
        );
    }

    public function store(Request $request): JsonResponse
    {
        $salon = $this->salon($request);
        abort_if($salon->products()->count() >= self::MAX_PRODUCTS, 422, self::MAX_PRODUCTS.' articles maximum.');
        $product = $salon->products()->create($this->validated($request, true));

        return (new ProductResource($product->refresh()))->response()->setStatusCode(201);
    }

    /** Un changement de prix ne touche pas les commandes passées (prix figés, B1). */
    public function update(Request $request, int $product): ProductResource
    {
        $item = $this->own($request, $product);
        $item->update($this->validated($request, false));

        return new ProductResource($item);
    }

    /** Les commandes passées gardent le nom et le prix de l'article supprimé. */
    public function destroy(Request $request, int $product): Response
    {
        $item = $this->own($request, $product);
        $this->deletePhoto($item->photo);
        $item->delete();

        return response()->noContent();
    }

    public function photo(Request $request, int $product): ProductResource
    {
        $item = $this->own($request, $product);
        $request->validate(['image' => ['required', 'image', 'mimes:jpg,jpeg,png,webp', 'max:5120']]);
        /** @var UploadedFile $file */
        $file = $request->file('image');

        $path = $file->storeAs('salons/'.$item->salon_id.'/products', Str::random(32).'.'.($file->guessExtension() ?? 'jpg'), 'public');
        Thumbs::make($path);
        $this->deletePhoto($item->photo);
        $item->photo = $path;
        $item->save();

        return new ProductResource($item);
    }

    private function own(Request $request, int $id): Product
    {
        return $this->salon($request)->products()->findOrFail($id);
    }

    private function deletePhoto(?string $path): void
    {
        if ($path && ! str_starts_with($path, 'http')) {
            Storage::disk('public')->delete([$path, Thumbs::pathFor($path)]);
        }
    }

    /**
     * @return array<string, mixed>
     */
    private function validated(Request $request, bool $creating): array
    {
        $req = $creating ? 'required' : 'sometimes';

        return $request->validate([
            'name' => [$req, 'string', 'min:2', 'max:120'],
            'price' => [$req, 'integer', 'min:100', 'max:5000000'],
            'category' => [$req, 'in:'.implode(',', Product::CATEGORIES)],
            'description' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'in_stock' => ['sometimes', 'boolean'],
            'is_active' => ['sometimes', 'boolean'],
        ]);
    }
}
