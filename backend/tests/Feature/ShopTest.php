<?php

namespace Tests\Feature;

use App\Models\Order;
use App\Models\Payment;
use App\Models\Product;
use App\Models\Salon;
use App\Models\User;
use App\Notifications\NewOrder;
use App\Notifications\OrderUpdated;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Notification;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Boutique des salons, côté cliente (CONCEPTION §18). */
class ShopTest extends TestCase
{
    use RefreshDatabase;

    private Salon $salon;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        $this->salon = Salon::factory()->approved()->create(['name' => 'Maison Akossiwa', 'city' => 'Lomé']);
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001']);
    }

    private function order(array $override = []): TestResponse
    {
        $p = Product::factory()->for($this->salon)->create(['price' => 2500, 'name' => 'Mèches X-Pression']);

        return $this->postJson('/api/v1/orders', array_merge([
            'salon' => $this->salon->slug,
            'items' => [['product_id' => $p->id, 'quantity' => 2]],
            'fulfillment' => 'pickup',
            'payment_mode' => 'on_site',
        ], $override));
    }

    public function test_salon_shop_lists_only_active_products(): void
    {
        Product::factory()->for($this->salon)->create(['name' => 'Beurre de karité', 'price' => 3000]);
        Product::factory()->for($this->salon)->soldOut()->create(['name' => 'Huile de ricin']);
        Product::factory()->for($this->salon)->hidden()->create();

        $this->getJson("/api/v1/salons/{$this->salon->slug}/products")->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.name', 'Beurre de karité') // disponibles d'abord
            ->assertJsonPath('data.1.in_stock', false);
        $this->getJson("/api/v1/salons/{$this->salon->slug}")->assertJsonPath('data.products_count', 2);
    }

    public function test_search_finds_products_across_salons_with_their_salon(): void
    {
        Product::factory()->for($this->salon)->create(['name' => 'Mèches X-Pression ombré']);
        $other = Salon::factory()->approved()->create(['name' => 'Glam House', 'city' => 'Kara']);
        Product::factory()->for($other)->create(['name' => 'Mèches bouclées']);
        Product::factory()->for(Salon::factory())->create(['name' => 'Mèches cachées']); // salon non validé
        Product::factory()->for($this->salon)->hidden()->create(['name' => 'Mèches masquées']);
        Product::factory()->for($this->salon)->create(['name' => 'Beurre de karité']);

        $this->getJson('/api/v1/products?q=meches')->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonStructure(['data' => [['id', 'name', 'price', 'photo', 'in_stock', 'salon' => ['slug', 'name', 'city']]]]);
        $this->getJson('/api/v1/products?q=meches&city=kara')->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.salon.name', 'Glam House');
    }

    public function test_product_detail_shows_its_salon(): void
    {
        $p = Product::factory()->for($this->salon)->create();
        $this->getJson("/api/v1/products/{$p->id}")->assertOk()->assertJsonPath('data.salon.slug', $this->salon->slug);

        $hidden = Product::factory()->for($this->salon)->hidden()->create();
        $this->getJson("/api/v1/products/{$hidden->id}")->assertNotFound();
    }

    public function test_order_pickup_paid_at_salon_total_computed_by_server(): void
    {
        Notification::fake();
        Sanctum::actingAs($this->client);

        // B1 : un prix envoyé par l'appli est ignoré.
        $res = $this->order(['total' => 10, 'note' => 'Couleur 1B'])->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.total', 5000)
            ->assertJsonPath('data.items.0.name', 'Mèches X-Pression')
            ->assertJsonPath('data.items.0.unit_price', 2500)
            ->assertJsonPath('data.payment_status', 'on_site')
            ->assertJsonPath('data.can_pay', false);
        $this->assertMatchesRegularExpression('/^GC[A-Z0-9]{6}$/', $res->json('data.reference'));
        Notification::assertSentTo($this->salon->owner, NewOrder::class);

        // Prix figé : un changement de prix ne touche pas la commande.
        Product::query()->update(['price' => 9000]);
        $this->getJson('/api/v1/orders/'.$res->json('data.reference'))->assertJsonPath('data.total', 5000);
        $this->getJson('/api/v1/orders')->assertJsonCount(1, 'data');
    }

    public function test_delivery_needs_a_position_or_an_address(): void
    {
        Sanctum::actingAs($this->client);
        $this->order(['fulfillment' => 'delivery'])->assertUnprocessable()->assertJsonValidationErrors(['delivery_address']);
        $this->order(['fulfillment' => 'delivery', 'delivery_address' => 'Bè'])->assertUnprocessable(); // trop vague

        // Localisation refusée ou impossible : une adresse décrite suffit.
        $this->order(['fulfillment' => 'delivery', 'delivery_address' => 'Bè Kpota, rue de la pharmacie, portail bleu'])
            ->assertCreated()->assertJsonPath('data.delivery.lat', null);

        $this->order([
            'fulfillment' => 'delivery', 'delivery_lat' => 6.1725, 'delivery_lng' => 1.2314,
            'delivery_address' => 'Portail bleu après la pharmacie',
        ])->assertCreated()->assertJsonPath('data.delivery.address', 'Portail bleu après la pharmacie');
    }

    public function test_cannot_order_hidden_sold_out_or_other_salon_products(): void
    {
        Sanctum::actingAs($this->client);
        foreach ([
            Product::factory()->for($this->salon)->soldOut()->create(),
            Product::factory()->for($this->salon)->hidden()->create(),
            Product::factory()->create(), // B2 : autre salon
        ] as $p) {
            $this->postJson('/api/v1/orders', [
                'salon' => $this->salon->slug, 'fulfillment' => 'pickup', 'payment_mode' => 'on_site',
                'items' => [['product_id' => $p->id, 'quantity' => 1]],
            ])->assertUnprocessable();
        }
        $this->assertSame(0, Order::count());
    }

    public function test_order_limits(): void
    {
        Sanctum::actingAs($this->client);
        $p = Product::factory()->for($this->salon)->create();
        $this->order(['items' => [['product_id' => $p->id, 'quantity' => 11]]])->assertUnprocessable();

        // B3 : 3 commandes en attente par salon au plus.
        $this->order()->assertCreated();
        $this->order()->assertCreated();
        $this->order()->assertCreated();
        $this->order()->assertStatus(429);
    }

    public function test_online_payment_only_after_salon_confirmation(): void
    {
        Notification::fake();
        Sanctum::actingAs($this->client);
        $ref = $this->order(['payment_mode' => 'online'])->assertJsonPath('data.payment_status', 'unpaid')->json('data.reference');

        // B4 : pas encore confirmée par le salon.
        $this->postJson("/api/v1/orders/{$ref}/pay", ['method' => 'tmoney', 'phone' => '+22890000001'])->assertStatus(409);

        Order::where('reference', $ref)->update(['status' => 'confirmed']);
        $this->getJson("/api/v1/orders/{$ref}")->assertJsonPath('data.can_pay', true);
        $payment = $this->postJson("/api/v1/orders/{$ref}/pay", ['method' => 'tmoney', 'phone' => '+22890000001'])
            ->assertCreated()->assertJsonPath('data.amount', 5000)->json('data.id');

        $this->postJson("/api/v1/dev/payments/{$payment}/simulate", ['status' => 'succeeded'])->assertOk();
        $this->getJson("/api/v1/orders/{$ref}")->assertJsonPath('data.payment_status', 'paid')->assertJsonPath('data.can_pay', false);

        // B8 : rejouer ne change rien.
        $this->postJson("/api/v1/dev/payments/{$payment}/simulate", ['status' => 'succeeded'])->assertOk();
        $this->assertSame(1, Payment::where('status', 'succeeded')->count());
    }

    public function test_client_cancels_unpaid_order_but_not_a_paid_one(): void
    {
        Notification::fake();
        Sanctum::actingAs($this->client);
        $ref = $this->order()->json('data.reference');
        $this->postJson("/api/v1/orders/{$ref}/cancel")->assertOk()->assertJsonPath('data.status', 'cancelled');
        Notification::assertSentTo($this->salon->owner, OrderUpdated::class);

        $paid = $this->order(['payment_mode' => 'online'])->json('data.reference');
        Order::where('reference', $paid)->update(['status' => 'confirmed', 'payment_status' => 'paid']);
        $this->postJson("/api/v1/orders/{$paid}/cancel")->assertStatus(409); // B5
    }

    public function test_orders_are_private(): void
    {
        Sanctum::actingAs($this->client);
        $ref = $this->order()->json('data.reference');

        Sanctum::actingAs(User::factory()->create());
        $this->getJson("/api/v1/orders/{$ref}")->assertNotFound();
        $this->postJson("/api/v1/orders/{$ref}/cancel")->assertNotFound();
    }

    public function test_guest_cannot_order(): void
    {
        $this->order()->assertUnauthorized();
    }
}
