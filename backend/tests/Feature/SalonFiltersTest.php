<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Category;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * Filtres de recherche et prochains créneaux (CONCEPTION §15, risques F1 à F4).
 * « Maintenant » = lundi 7 décembre 2026, 10:00 à Lomé (UTC+0).
 */
class SalonFiltersTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 10:00:00', 'UTC'));
    }

    private function salon(array $attrs = [], int $price = 5000, int $duration = 60): Salon
    {
        $salon = Salon::factory()->approved()->withStandardHours()->create($attrs + ['seats' => 1]);
        Service::factory()->for($salon)->create(['price' => $price, 'duration_min' => $duration]);

        return $salon;
    }

    /** Remplit la journée du salon (un poste) entre deux heures locales. */
    private function fill(Salon $salon, string $from, string $to): void
    {
        Booking::forceCreate([
            'reference' => 'GU'.Str::upper(Str::random(6)), 'user_id' => User::factory()->create()->id,
            'salon_id' => $salon->id, 'service_id' => $salon->services()->first()->id,
            'starts_at' => Carbon::parse($from, 'UTC'), 'ends_at' => Carbon::parse($to, 'UTC'),
            'price' => 5000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);
    }

    private function slugs(string $query): array
    {
        return collect($this->getJson('/api/v1/salons?'.$query)->assertOk()->json('data'))->pluck('slug')->sort()->values()->all();
    }

    public function test_max_price_keeps_salons_with_a_service_at_or_under_it(): void
    {
        $cheap = $this->salon(['slug' => 'cheap'], 2000);
        $this->salon(['slug' => 'dear'], 15000);

        $this->assertSame(['cheap'], $this->slugs('max_price=3000'));
        $this->assertSame(['cheap', 'dear'], $this->slugs('max_price=15000'));
    }

    public function test_max_price_and_category_apply_to_the_same_service(): void
    {
        $tresses = Category::factory()->create(['slug' => 'tresses']);
        $s = $this->salon(['slug' => 'mixte'], 2000); // service bon marché, autre catégorie
        Service::factory()->for($s)->create(['price' => 20000, 'category_id' => $tresses->id]);

        // F2 : pas de tresses à moins de 5 000 dans ce salon.
        $this->assertSame([], $this->slugs('category=tresses&max_price=5000'));
        $this->assertSame(['mixte'], $this->slugs('category=tresses&max_price=20000'));
    }

    public function test_open_now_uses_local_hours_and_closures(): void
    {
        $this->salon(['slug' => 'ouvert']); // lun-sam 09:00-18:00
        $closed = $this->salon(['slug' => 'ferme-aujourdhui']);
        $closed->closures()->create(['date' => '2026-12-07']);
        $late = Salon::factory()->approved()->create(['slug' => 'apres-midi']);
        $late->openingHours()->create(['weekday' => 1, 'opens_at' => '14:00', 'closes_at' => '20:00']);

        $this->assertSame(['ouvert'], $this->slugs('open_now=1'));
    }

    public function test_available_today_needs_at_least_one_free_slot_left(): void
    {
        $this->salon(['slug' => 'libre']);
        $full = $this->salon(['slug' => 'complet']);
        $this->fill($full, '2026-12-07 09:00', '2026-12-07 18:00');
        $closed = $this->salon(['slug' => 'ferme']);
        $closed->closures()->create(['date' => '2026-12-07']);

        $this->assertSame(['libre'], $this->slugs('available=today'));
        // Demain, tout le monde a de la place.
        $this->assertSame(['complet', 'ferme', 'libre'], $this->slugs('available=tomorrow'));
    }

    public function test_available_today_respects_lead_time_at_end_of_day(): void
    {
        Carbon::setTestNow(Carbon::parse('2026-12-07 17:30:00', 'UTC'));
        $this->salon(['slug' => 'tard']);

        // F3 : 17:30 + 1 h de délai > dernier créneau d'une heure (17:00).
        $this->assertSame([], $this->slugs('available=today'));
    }

    public function test_filters_are_validated(): void
    {
        $this->getJson('/api/v1/salons?available=hier&max_price=-1')
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['available', 'max_price']);
    }

    public function test_next_slots_returns_the_first_free_times_of_the_shortest_service(): void
    {
        $salon = $this->salon(['slug' => 'akossiwa'], 5000, 120);
        Service::factory()->for($salon)->create(['name' => 'Coupe', 'price' => 3000, 'duration_min' => 30]);

        $res = $this->getJson('/api/v1/salons/akossiwa/next-slots')->assertOk()
            ->assertJsonPath('data.service.name', 'Coupe')
            ->assertJsonPath('data.date', '2026-12-07');
        // 10:00 + 1 h de délai : premier créneau à 11:00 ; 4 au plus.
        $this->assertSame(['11:00', '11:30', '12:00', '12:30'], array_column($res->json('data.slots'), 'time'));
    }

    public function test_next_slots_can_target_a_given_service(): void
    {
        $salon = $this->salon(['slug' => 'akossiwa'], 3000, 30);
        $long = Service::factory()->for($salon)->create(['name' => 'Nattes', 'duration_min' => 90]);

        // « Reprendre ce rendez-vous » : les créneaux de la prestation reprise.
        $this->getJson("/api/v1/salons/akossiwa/next-slots?service_id={$long->id}")->assertOk()
            ->assertJsonPath('data.service.name', 'Nattes');
        // Prestation d'un autre salon : ignorée, on revient à la plus courte.
        $other = Service::factory()->for(Salon::factory()->approved())->create();
        $this->getJson("/api/v1/salons/akossiwa/next-slots?service_id={$other->id}")->assertOk()
            ->assertJsonPath('data.service.duration_min', 30);
    }

    public function test_next_slots_moves_to_the_next_open_day(): void
    {
        $salon = $this->salon(['slug' => 'akossiwa'], 3000, 30);
        $this->fill($salon, '2026-12-07 11:00', '2026-12-07 18:00');

        $res = $this->getJson('/api/v1/salons/akossiwa/next-slots')->assertOk();
        $res->assertJsonPath('data.date', '2026-12-08');
        $this->assertSame(['09:00', '09:30', '10:00', '10:30'], array_column($res->json('data.slots'), 'time'));
    }

    public function test_next_slots_is_empty_without_service_or_for_hidden_salon(): void
    {
        Salon::factory()->approved()->withStandardHours()->create(['slug' => 'vide']);
        $this->getJson('/api/v1/salons/vide/next-slots')->assertOk()->assertJsonPath('data', null);

        Salon::factory()->create(['slug' => 'en-attente']);
        $this->getJson('/api/v1/salons/en-attente/next-slots')->assertNotFound();
    }

    public function test_logged_in_client_does_not_see_slots_where_she_is_already_booked(): void
    {
        // R9 : elle ne pourrait pas les réserver ; on ne les lui propose pas.
        $salon = $this->salon(['slug' => 'akossiwa'], 3000, 30);
        $other = $this->salon(['slug' => 'ailleurs']);
        $client = User::factory()->create();
        Booking::forceCreate([
            'reference' => 'GUBUSY01', 'user_id' => $client->id, 'salon_id' => $other->id,
            'service_id' => $other->services()->first()->id,
            'starts_at' => Carbon::parse('2026-12-08 09:00', 'UTC'), 'ends_at' => Carbon::parse('2026-12-08 10:00', 'UTC'),
            'price' => 5000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);
        $service = $salon->services()->first()->id;
        $times = fn () => array_column($this->getJson("/api/v1/salons/akossiwa/slots?service_id={$service}&date=2026-12-08")->json('data.slots'), 'time');

        $this->assertContains('09:00', $times()); // visiteuse : tout
        Sanctum::actingAs($client);
        $this->assertNotContains('09:00', $times());
        $this->assertNotContains('09:30', $times());
        $this->assertContains('10:00', $times());

        $this->travelTo(Carbon::parse('2026-12-08 07:00', 'UTC'));
        $this->assertSame('10:00', $this->getJson('/api/v1/salons/akossiwa/next-slots')->json('data.slots.0.time'));
    }
}
