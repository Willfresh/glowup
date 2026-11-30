<?php

namespace Database\Seeders;

use App\Models\Order;
use App\Models\Product;
use App\Models\Salon;
use App\Models\User;
use Illuminate\Database\Seeder;

/**
 * Boutique de démonstration (CONCEPTION §18) : articles de quelques salons et une
 * commande à confirmer pour le compte salon. Sans photo : le salon ajoute les siennes.
 * Rejouable sans doublon.
 */
class ShopSeeder extends Seeder
{
    public function run(): void
    {
        /** @var array<string, list<array{0: string, 1: string, 2: int, 3: string, 4?: bool}>> $catalog */
        $catalog = [
            'maison-akossiwa' => [
                ['Mèches X-Pression 1B', 'meches', 1500, 'Paquet de mèches pour tresses, couleur noir naturel (1B), 165 cm.'],
                ['Mèches X-Pression ombré', 'meches', 2000, 'Dégradé noir et cuivré, idéal pour les box braids.'],
                ['Beurre de karité pur', 'soins', 2500, 'Karité non raffiné du nord du Togo, pot de 250 g. Nourrit cheveux et peau.'],
                ['Huile de ricin', 'capillaires', 3000, 'Flacon de 100 ml, pour les pointes et la croissance.'],
                ['Bonnet en satin', 'accessoires', 2000, 'Protège les tresses et les cheveux la nuit.', false],
                ['Spray hydratant pour tresses', 'capillaires', 3500, 'Rafraîchit le cuir chevelu entre deux lavages.'],
            ],
            'elegance-by-dede' => [
                ['Mèches bouclées (water wave)', 'meches', 4500, 'Mèches ondulées pour crochet braids, 3 paquets.'],
                ['Gel coiffant tenue forte', 'capillaires', 2500, 'Pour les bords et les chignons.'],
                ['Peigne à queue', 'accessoires', 500, 'Peigne fin pour les raies nettes.'],
            ],
            'nail-studio-lome' => [
                ['Vernis semi-permanent', 'maquillage', 3000, 'Tenue deux à trois semaines. Plusieurs teintes au salon.'],
                ['Huile pour cuticules', 'soins', 2000, 'Stylo pratique à glisser dans le sac.'],
            ],
            'zen-spa-baguida' => [
                ['Savon noir africain', 'soins', 1500, 'Savon traditionnel, peaux normales à grasses.'],
                ['Huile de massage coco', 'soins', 4000, 'Coco et citronnelle, flacon de 200 ml.'],
            ],
        ];

        foreach ($catalog as $slug => $items) {
            $salon = Salon::where('slug', $slug)->first();
            if (! $salon) {
                continue;
            }
            foreach ($items as $item) {
                $product = Product::firstOrNew(['salon_id' => $salon->id, 'name' => $item[0]]);
                $product->salon_id = $salon->id;
                $product->fill(['category' => $item[1], 'price' => $item[2], 'description' => $item[3], 'in_stock' => $item[4] ?? true, 'is_active' => true]);
                $product->save();
            }
        }

        // Une commande à confirmer chez Maison Akossiwa, passée par la cliente de démo.
        $client = User::where('email', 'client@glowup.test')->first();
        $akossiwa = Salon::where('slug', 'maison-akossiwa')->first();
        if ($client && $akossiwa && ! Order::where('reference', 'GCDEMO01')->exists()) {
            $meches = Product::where('salon_id', $akossiwa->id)->where('name', 'Mèches X-Pression 1B')->first();
            $karite = Product::where('salon_id', $akossiwa->id)->where('name', 'Beurre de karité pur')->first();
            $order = Order::forceCreate([
                'reference' => 'GCDEMO01', 'user_id' => $client->id, 'salon_id' => $akossiwa->id,
                'status' => 'pending', 'fulfillment' => 'delivery',
                'delivery_lat' => 6.1375, 'delivery_lng' => 1.2123, 'delivery_address' => 'Bè Kpota, portail bleu après la pharmacie',
                'payment_mode' => 'on_site', 'payment_status' => 'on_site',
                'total' => $meches->price * 4 + $karite->price,
                'note' => 'Pour mes box braids de samedi.',
            ]);
            $order->items()->forceCreate(['product_id' => $meches->id, 'name' => $meches->name, 'unit_price' => $meches->price, 'quantity' => 4]);
            $order->items()->forceCreate(['product_id' => $karite->id, 'name' => $karite->name, 'unit_price' => $karite->price, 'quantity' => 1]);
        }
    }
}
