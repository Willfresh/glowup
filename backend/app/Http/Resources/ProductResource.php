<?php

namespace App\Http\Resources;

use App\Support\Media;
use App\Support\Thumbs;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** Article de boutique ; avec son salon dans la recherche et la fiche article. @mixin \App\Models\Product */
class ProductResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'name' => $this->name,
            'description' => $this->description,
            'price' => $this->price,
            'category' => $this->category,
            'photo' => Media::url($this->photo),
            'photo_thumb' => Thumbs::url($this->photo),
            'in_stock' => $this->in_stock,
            'is_active' => $this->when($request->is('api/v1/pro/*'), $this->is_active),
            'salon' => $this->whenLoaded('salon', fn () => [
                'slug' => $this->salon->slug,
                'name' => $this->salon->name,
                'city' => $this->salon->city,
                'district' => $this->salon->district,
                'cover_thumb' => Thumbs::url($this->salon->cover),
                'phone' => $this->salon->phone,
            ]),
        ];
    }
}
