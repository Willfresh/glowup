<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ProductResource;
use App\Models\City;
use App\Models\Product;
use App\Models\Salon;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** Boutique publique : articles d'un salon, recherche sur tous les salons, fiche article. */
class ProductController extends Controller
{
    /** Articles d'un salon validé : disponibles d'abord. */
    public function forSalon(Salon $salon): AnonymousResourceCollection
    {
        abort_unless($salon->status === 'approved', 404);

        return ProductResource::collection(
            $salon->products()->where('is_active', true)->orderByDesc('in_stock')->orderBy('name')->get()
        );
    }

    /** Recherche d'articles sur tous les salons validés (texte, catégorie, ville). */
    public function index(Request $request): AnonymousResourceCollection
    {
        $data = $request->validate([
            'q' => ['nullable', 'string', 'max:80'],
            'category' => ['nullable', 'in:'.implode(',', Product::CATEGORIES)],
            'city' => ['nullable', 'string', 'max:80'],
        ]);

        $query = Product::query()->with('salon')
            ->where('is_active', true)
            ->whereHas('salon', fn (Builder $q) => $q->visible()
                ->when($data['city'] ?? null, fn (Builder $q, $city) => $q->where('city', City::resolve($city)?->name ?? $city)))
            ->when($data['category'] ?? null, fn (Builder $q, $category) => $q->where('category', $category))
            ->when(trim($data['q'] ?? '') !== '', function (Builder $q) use ($data) {
                foreach (preg_split('/\s+/', Product::normalize(trim($data['q']))) as $word) {
                    $q->where('search_text', 'like', '%'.addcslashes($word, '%_').'%');
                }
            })
            ->orderByDesc('in_stock')->orderBy('price');

        return ProductResource::collection($query->paginate(20)->withQueryString());
    }

    public function show(Product $product): ProductResource
    {
        $product->load('salon');
        abort_unless($product->is_active && $product->salon->status === 'approved', 404);

        return new ProductResource($product);
    }
}
