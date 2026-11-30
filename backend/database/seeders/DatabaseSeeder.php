<?php

namespace Database\Seeders;

use App\Models\Booking;
use App\Models\Category;
use App\Models\City;
use App\Models\Conversation;
use App\Models\Review;
use App\Models\Salon;
use App\Models\User;
use App\Services\ReviewService;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

/**
 * Données de démonstration (développement uniquement).
 *
 * Comptes de démo — mot de passe commun : « glowup2026 »
 *   client : client@glowup.test
 *   salon  : salon@glowup.test   (propriétaire de « Maison Akossiwa »)
 *   admin  : admin@glowup.test
 */
class DatabaseSeeder extends Seeder
{
    private const PASSWORD = 'glowup2026';

    public function run(): void
    {
        $categories = collect([
            ['Tresses', 'tresses', 'brush'],
            ['Coupe & coiffure', 'coiffure', 'scissor'],
            ['Barbier', 'barbier', 'man'],
            ['Ongles', 'ongles', 'magic_star'],
            ['Soins visage', 'soins-visage', 'emoji_happy'],
            ['Maquillage', 'maquillage', 'brush_2'],
            ['Massage & spa', 'spa', 'drop'],
        ])->mapWithKeys(fn ($c, $i) => [$c[1] => Category::create([
            'name' => $c[0], 'slug' => $c[1], 'icon' => $c[2], 'position' => $i,
        ])]);

        $client = User::factory()->create(['name' => 'Ama Mensah', 'email' => 'client@glowup.test', 'phone' => '+22890000001', 'password' => self::PASSWORD]);
        $admin = User::factory()->admin()->create(['name' => 'Admin GlowUp', 'email' => 'admin@glowup.test', 'password' => self::PASSWORD]);
        $owner = User::factory()->salonOwner()->create(['name' => 'Akossiwa Ahadji', 'email' => 'salon@glowup.test', 'phone' => '+22890000002', 'password' => self::PASSWORD]);

        $salons = [
            ['Maison Akossiwa', 'institut', 'Bè', 6.1319, 1.2391, 2, 'Institut de beauté chaleureux : tresses, soins du visage et ongles, dans un cadre calme.', [
                ['tresses', 'Tresses box braids', 15000, 240], ['tresses', 'Nattes collées', 6000, 90],
                ['soins-visage', 'Soin hydratant visage', 10000, 60], ['ongles', 'Pose vernis semi-permanent', 5000, 45],
            ]],
            ['Kossi Barber Club', 'barbier', 'Tokoin', 6.1520, 1.2160, 3, 'Coupes nettes, dégradés et taille de barbe à l\'ancienne.', [
                ['barbier', 'Coupe dégradé', 2500, 30], ['barbier', 'Taille de barbe', 1500, 20], ['barbier', 'Coupe + barbe', 3500, 45],
            ]],
            ['Élégance by Dédé', 'coiffure', 'Adidogomé', 6.1650, 1.1700, 2, 'Salon de coiffure femme : défrisage, brushing, coiffures de cérémonie.', [
                ['coiffure', 'Brushing', 4000, 45], ['coiffure', 'Coiffure de mariage', 25000, 120], ['maquillage', 'Maquillage soirée', 12000, 60],
            ]],
            ['Nail Studio Lomé', 'institut', 'Agoè', 6.2280, 1.2050, 1, 'Spécialiste des ongles : gel, capsules, nail art.', [
                ['ongles', 'Gel complet', 12000, 90], ['ongles', 'Nail art (par ongle)', 1000, 15],
            ]],
            ['Zen Spa Baguida', 'institut', 'Baguida', 6.1640, 1.3200, 2, 'Massages relaxants et soins du corps face à la mer.', [
                ['spa', 'Massage relaxant 1 h', 18000, 60], ['soins-visage', 'Gommage visage', 8000, 45],
            ]],
            ['Chez Yao Coiffure', 'independant', 'Nyékonakpoè', 6.1330, 1.2050, 1, 'Coiffeur indépendant, sur rendez-vous.', [
                ['barbier', 'Coupe homme', 2000, 30], ['tresses', 'Tresses homme', 5000, 90],
            ]],
            ['Beauté Royale Kara', 'institut', 'Kara centre', 9.5511, 1.1861, 2, 'Institut complet au cœur de Kara.', [
                ['soins-visage', 'Soin éclat', 9000, 60], ['maquillage', 'Maquillage jour', 7000, 45],
            ]],
            // Autres villes : la recherche par ville et « autour de moi » couvre tout le Togo.
            ['Tresses & Co Kpalimé', 'coiffure', 'Centre-ville', 6.9010, 0.6320, 2, 'Tresses, vanilles et nattes au pied du mont Agou.', [
                ['tresses', 'Vanilles', 8000, 150], ['tresses', 'Nattes collées', 4000, 90], ['coiffure', 'Brushing', 3000, 45],
            ]],
            ['Sokodé Style Barber', 'barbier', 'Komah', 8.9850, 1.1350, 2, 'Barbershop moderne : dégradés, barbe et soins homme.', [
                ['barbier', 'Coupe dégradé', 2000, 30], ['barbier', 'Coupe + barbe', 3000, 45],
            ]],
            ['Éclat Atakpamé', 'institut', 'Djama', 7.5300, 1.1250, 1, 'Soins du visage et maquillage sur rendez-vous.', [
                ['soins-visage', 'Soin hydratant visage', 8000, 60], ['maquillage', 'Maquillage jour', 6000, 45],
            ]],
        ];

        foreach ($salons as $i => [$name, $type, $district, $lat, $lng, $seats, $desc, $services]) {
            $city = City::nearest($lat, $lng)->name; // ville du référentiel, jamais écrite en dur
            $salon = new Salon([
                'name' => $name, 'slug' => Str::slug($name), 'type' => $type, 'description' => $desc,
                'phone' => '+22891'.str_pad((string) $i, 6, '0', STR_PAD_LEFT), 'city' => $city, 'district' => $district,
                'address' => $district.', '.$city, 'latitude' => $lat, 'longitude' => $lng, 'seats' => $seats,
            ]);
            $salon->user_id = $i === 0 ? $owner->id : User::factory()->salonOwner()->create()->id;
            $salon->status = 'approved';
            $salon->approved_at = now();
            $salon->save();

            foreach (range(1, 6) as $day) {
                $salon->openingHours()->create(['weekday' => $day, 'opens_at' => '08:30', 'closes_at' => $day === 6 ? '20:00' : '19:00']);
            }
            foreach ($services as [$cat, $sName, $price, $duration]) {
                $salon->services()->create([
                    'category_id' => $categories[$cat]->id, 'name' => $sName, 'price' => $price, 'duration_min' => $duration,
                ]);
            }
        }

        // Photos de démo (Unsplash, voir docs/PHOTOS.md) copiées sur le disque public.
        $photos = [
            'maison-akossiwa' => ['salon-1', 'tresses-1', 'soins-visage-1', 'ongles-3'],
            'kossi-barber-club' => ['salon-6', 'barbier-1', 'barbier-2', 'barbier-3'],
            'elegance-by-dede' => ['coiffure-3', 'coiffure-1', 'coiffure-4', 'maquillage-1'],
            'nail-studio-lome' => ['ongles-1', 'ongles-2', 'ongles-3', 'salon-2'],
            'zen-spa-baguida' => ['spa-2', 'spa-1', 'spa-4', 'spa-5'],
            'chez-yao-coiffure' => ['salon-4', 'barbier-4', 'tresses-2'],
            'beaute-royale-kara' => ['salon-3', 'soins-visage-3', 'maquillage-2', 'maquillage-4'],
            'tresses-co-kpalime' => ['tresses-2', 'tresses-1', 'coiffure-1'],
            'sokode-style-barber' => ['barbier-3', 'barbier-1', 'barbier-4'],
            'eclat-atakpame' => ['soins-visage-3', 'maquillage-2', 'salon-2'],
            'glam-house' => ['coiffure-2'],
        ];
        $disk = Storage::disk('public');
        foreach (glob(database_path('seeders/photos/*.jpg')) as $file) {
            $disk->put('demo/'.basename($file), file_get_contents($file));
        }
        foreach ($photos as $slug => $files) {
            $salon = Salon::where('slug', $slug)->first();
            if (! $salon) {
                continue;
            }
            $salon->forceFill(['cover' => 'demo/'.$files[0].'.jpg'])->save();
            foreach (array_slice($files, 1) as $pos => $f) {
                $salon->photos()->create(['path' => 'demo/'.$f.'.jpg', 'position' => $pos]);
            }
        }

        // Agenda de démo pour le compte salon (Maison Akossiwa) : RDV payés autour d'aujourd'hui.
        $akossiwa = Salon::where('slug', 'maison-akossiwa')->first();
        $names = ['Kossi Mensah', 'Afi Lawson', 'Yawa Agbeko', 'Mawuli Dossou', 'Essi Kponton'];
        $clients = collect($names)->map(fn ($n, $i) => User::factory()->create(['name' => $n, 'phone' => '+2289200000'.$i]));
        $srv = $akossiwa->services()->orderBy('id')->get();
        $tz = config('glowup.timezone');
        $today = now($tz)->startOfDay();
        $demo = [
            // [jour relatif, heure locale, client, prestation, statut]
            [0, now($tz)->subHours(2)->format('H:00'), 0, 1, 'confirmed'],
            [0, now($tz)->addHours(3)->format('H:00'), 1, 2, 'confirmed'],
            [1, '10:00', 2, 0, 'confirmed'],
            [1, '15:00', 3, 3, 'confirmed'],
            [2, '09:00', 4, 2, 'confirmed'],
            [-1, '11:00', 0, 3, 'completed'],
            [-2, '14:00', 2, 1, 'completed'],
            [-3, '10:00', 3, 1, 'no_show'],
        ];
        // Jours d'ouverture seulement : « 0 » = aujourd'hui ou le prochain jour ouvert,
        // « 1 » = le jour ouvert suivant, « -1 » = le dernier jour ouvert passé…
        $openDays = $akossiwa->openingHours()->pluck('weekday')->all();
        $openDay = function (int $n) use ($today, $openDays) {
            $d = $today->copy();
            $step = $n < 0 ? -1 : 1;
            if ($n < 0) {
                $d->subDay();
            }
            $left = $n < 0 ? -$n - 1 : $n;
            while (true) {
                if (in_array($d->isoWeekday(), $openDays, true)) {
                    if ($left === 0) {
                        return $d;
                    }
                    $left--;
                }
                $d->addDays($step);
            }
        };
        $isToday = $openDay(0)->isSameDay($today);
        foreach ($demo as $k => [$day, $time, $ci, $si, $status]) {
            // Les heures « relatives à maintenant » n'ont de sens qu'aujourd'hui, en pleine journée
            // (un seed lancé la nuit placerait des RDV à 04:00 ou 23:00, hors horaires).
            $hour = (int) now($tz)->format('H');
            if ($day === 0 && (! $isToday || $hour < 11 || $hour > 15)) {
                $time = $k === 0 ? '10:00' : '15:00';
            }
            $starts = $openDay($day)->setTimeFromTimeString($time)->utc();
            Booking::forceCreate([
                'reference' => 'GUDEMO'.str_pad((string) $k, 2, '0', STR_PAD_LEFT),
                'user_id' => $clients[$ci]->id, 'salon_id' => $akossiwa->id, 'service_id' => $srv[$si]->id,
                'starts_at' => $starts, 'ends_at' => $starts->copy()->addMinutes($srv[$si]->duration_min),
                'price' => $srv[$si]->price, 'status' => $status, 'payment_status' => 'paid',
            ]);
        }

        // Avis de démo : de vrais avis liés à des RDV honorés, la note du salon en est calculée
        // (aucune note saisie à la main). Données de démonstration, pas de vrais clients.
        $reviewers = collect(['Kafui Agbo', 'Esso Tchalla', 'Mawuena Kpodar', 'Abla Sossou', 'Yao Amedjro', 'Delali Fiagan'])
            ->map(fn ($n, $i) => User::factory()->create(['name' => $n, 'phone' => '+2289300002'.$i]));
        $samples = [
            'maison-akossiwa' => [[5, 'Tresses box braids', 'Mes box braids ont tenu six semaines. Accueil chaleureux, on ne voit pas le temps passer.'], [5, 'Soin hydratant visage', 'Soin visage très doux, la peau est restée lumineuse plusieurs jours.'], [4, 'Nattes collées', 'Très bon travail, un peu d\'attente au début.']],
            'kossi-barber-club' => [[5, 'Coupe dégradé', 'Dégradé net, rapide, et ils respectent l\'heure du rendez-vous.'], [4, 'Coupe + barbe', 'Bonne coupe, ambiance sympa.']],
            'elegance-by-dede' => [[5, 'Coiffure de mariage', 'Coiffure de mariage parfaite, elle a tenu toute la journée.'], [4, 'Brushing', 'Brushing réussi, je reviendrai.']],
            'nail-studio-lome' => [[5, 'Gel complet', 'Pose gel impeccable et très propre.'], [5, 'Nail art (par ongle)', 'Le nail art est minutieux, exactement ce que je voulais.']],
            'zen-spa-baguida' => [[5, 'Massage relaxant 1 h', 'Une heure de massage vraiment relaxante, on ressort léger.'], [4, 'Gommage visage', 'Cadre calme, un peu cher mais ça vaut le coup.']],
            'chez-yao-coiffure' => [[4, 'Coupe homme', 'Coupe propre, Yao prend son temps.']],
            'beaute-royale-kara' => [[5, 'Maquillage jour', 'Enfin un bon institut à Kara ! Maquillage très réussi.']],
        ];
        $reviewService = app(ReviewService::class);
        foreach ($samples as $slug => $items) {
            $salon = Salon::where('slug', $slug)->first();
            if (! $salon) {
                continue;
            }
            // Chaque avis porte sur la prestation dont parle son commentaire.
            foreach ($items as $k => [$rating, $serviceName, $comment]) {
                $service = $salon->services()->where('name', $serviceName)->firstOrFail();
                $starts = $today->copy()->subDays(4 + $k * 3)->setTime(10, 0)->utc();
                $booking = Booking::forceCreate([
                    'reference' => 'GUREV'.strtoupper(substr($slug, 0, 2)).$k, 'user_id' => $reviewers[$k % $reviewers->count()]->id,
                    'salon_id' => $salon->id, 'service_id' => $service->id, 'starts_at' => $starts,
                    'ends_at' => $starts->copy()->addMinutes($service->duration_min), 'price' => $service->price,
                    'status' => 'completed', 'payment_status' => 'paid',
                ]);
                Review::forceCreate([
                    'booking_id' => $booking->id, 'user_id' => $booking->user_id, 'salon_id' => $salon->id,
                    'rating' => $rating, 'comment' => $comment, 'status' => 'visible',
                    'created_at' => $starts->copy()->addHours(5),
                ]);
            }
            $reviewService->recalculate($salon);
        }

        // Un salon en attente de validation (visible seulement par l'admin).
        $pending = new Salon(['name' => 'Glam House', 'slug' => 'glam-house', 'type' => 'coiffure', 'city' => 'Lomé', 'district' => 'Bè Kpota', 'latitude' => 6.14, 'longitude' => 1.25]);
        $pending->user_id = User::factory()->salonOwner()->create()->id;
        $pending->save();

        // Un second salon en attente, complet : l'admin peut le valider tout de suite.
        $elea = new Salon(['name' => 'Studio Éléa', 'slug' => 'studio-elea', 'type' => 'coiffure', 'city' => 'Lomé',
            'district' => 'Tokoin', 'address' => 'Tokoin Wuiti, près du marché', 'phone' => '+22893000011',
            'description' => 'Coiffure afro, locks et soins du cuir chevelu.', 'latitude' => 6.150, 'longitude' => 1.220, 'seats' => 2]);
        $elea->user_id = User::factory()->salonOwner()->create(['name' => 'Éléa Amegah', 'phone' => '+22893000010'])->id;
        $elea->cover = 'demo/coiffure-2.jpg';
        $elea->save();
        foreach (range(2, 6) as $day) {
            $elea->openingHours()->create(['weekday' => $day, 'opens_at' => '09:00', 'closes_at' => '18:30']);
        }
        $elea->services()->create(['category_id' => $categories['coiffure']->id, 'name' => 'Entretien locks', 'price' => 8000, 'duration_min' => 90]);
        $elea->services()->create(['category_id' => $categories['coiffure']->id, 'name' => 'Coupe afro', 'price' => 4000, 'duration_min' => 45]);

        // Un RDV annulé par le salon, payé : remboursement à faire par l'admin.
        $starts = $today->copy()->addDays(3)->setTime(11, 0)->utc();
        Booking::forceCreate([
            'reference' => 'GUDEMO99', 'user_id' => $client->id, 'salon_id' => $akossiwa->id, 'service_id' => $srv[1]->id,
            'starts_at' => $starts, 'ends_at' => $starts->copy()->addMinutes($srv[1]->duration_min), 'price' => $srv[1]->price,
            'status' => 'cancelled', 'payment_status' => 'refund_due', 'cancelled_at' => now(), 'cancelled_by' => 'salon',
            'cancel_reason' => 'Coiffeuse absente ce jour-là',
        ]);

        // Messagerie de démo (§16) : une question de la cliente, la réponse du salon (lue).
        $conv = Conversation::create(['user_id' => $client->id, 'salon_id' => $akossiwa->id]);
        $q = $conv->messages()->create(['sender_id' => $client->id, 'side' => 'client', 'created_at' => now()->subHours(3),
            'body' => 'Bonjour ! Vous faites les box braids jusqu\'à la taille ? Il faut apporter les mèches ?']);
        $a = $conv->messages()->create(['sender_id' => $owner->id, 'side' => 'salon', 'created_at' => now()->subHours(2),
            'body' => 'Bonjour Ama ! Oui, comptez environ 4 h. Les mèches sont comprises dans le prix.']);
        $conv->forceFill(['last_message_at' => $a->created_at, 'client_read_id' => $q->id, 'salon_read_id' => $a->id])->save();
        // Une note laissée à la réservation, visible dans l'agenda du salon.
        Booking::where('reference', 'GUDEMO01')->update(['note' => 'Première fois chez vous, je viens avec ma sœur.']);

        $this->call(ShopSeeder::class);

        // Vignettes légères des photos de démo (U3).
        Artisan::call('media:thumbs');
    }
}
