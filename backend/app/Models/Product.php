<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Str;

/** Article vendu par un salon (mèches, produits capillaires, soins…). */
class Product extends Model
{
    use HasFactory;

    public const CATEGORIES = ['meches', 'capillaires', 'soins', 'maquillage', 'accessoires', 'autre'];

    protected $fillable = ['name', 'description', 'price', 'category', 'in_stock', 'is_active'];

    protected function casts(): array
    {
        return [
            'price' => 'integer',
            'in_stock' => 'boolean',
            'is_active' => 'boolean',
        ];
    }

    /** Texte de recherche sans accents : « meches » trouve « Mèches » quelle que soit la base. */
    public static function normalize(string $text): string
    {
        return Str::lower(Str::ascii($text));
    }

    protected static function booted(): void
    {
        static::saving(function (Product $product): void {
            $product->search_text = Str::limit(self::normalize($product->name.' '.$product->description), 395, '');
        });
    }

    public function salon(): BelongsTo
    {
        return $this->belongsTo(Salon::class);
    }
}
