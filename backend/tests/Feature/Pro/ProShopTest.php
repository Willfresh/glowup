<?php

namespace Tests\Feature\Pro;

use App\Models\Order;
use App\Models\Product;
use App\Models\Salon;
use App\Models\User;
use App\Notifications\OrderUpdated;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;

/** Boutique, côté salon : articles et commandes (CONCEPTION §18). */
class ProShopTest extends ProTestCase
{
    private function order(array $attrs = [], ?Salon $salon = null): Order
    {
        $salon ??= $this->salon;
        $order = Order::forceCreate(array_merge([
            'reference' => 'GC'.Str::upper(Str::random(6)),
            'user_id' => (User::where('phone', '+22890000001')->first()
                ?? User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001']))->id,
            'salon_id' => $salon->id,
            'status' => 'pending',
            'fulfillment' => 'delivery',
            'delivery_lat' => 6.17,
            'delivery_lng' => 1.23,
            'delivery_address' => 'Portail bleu',
            'payment_mode' => 'on_site',
            'payment_status' => 'on_site',
            'total' => 5000,
        ], $attrs));
        $order->items()->forceCreate(['name' => 'Mèches', 'unit_price' => 2500, 'quantity' => 2]);

        return $order;
    }

    public function test_owner_manages_products(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->owner);

        $id = $this->postJson('/api/v1/pro/products', [
            'name' => 'Mèches X-Pression', 'price' => 2500, 'category' => 'meches', 'description' => 'Couleur 1B',
        ])->assertCreated()->assertJsonPath('data.in_stock', true)->json('data.id');

        $this->postJson('/api/v1/pro/products', ['name' => 'x', 'price' => 10, 'category' => 'inconnue'])
            ->assertUnprocessable()->assertJsonValidationErrors(['name', 'price', 'category']);

        $this->patchJson("/api/v1/pro/products/{$id}", ['in_stock' => false])->assertOk()->assertJsonPath('data.in_stock', false);
        $this->post("/api/v1/pro/products/{$id}/photo", ['image' => UploadedFile::fake()->image('m.jpg', 800, 800)], ['Accept' => 'application/json'])
            ->assertOk()->assertJsonPath('data.photo', fn ($url) => str_contains((string) $url, 'storage/'));
        $this->getJson('/api/v1/pro/products')->assertJsonCount(1, 'data');
        $this->deleteJson("/api/v1/pro/products/{$id}")->assertNoContent();
    }

    public function test_cannot_touch_another_salon_products_or_orders(): void
    {
        $foreign = Product::factory()->create();
        $foreignOrder = $this->order([], Salon::factory()->approved()->create());
        Sanctum::actingAs($this->owner);

        $this->patchJson("/api/v1/pro/products/{$foreign->id}", ['price' => 100])->assertNotFound(); // B7
        $this->postJson("/api/v1/pro/orders/{$foreignOrder->reference}/confirm")->assertNotFound();
        $this->getJson('/api/v1/pro/orders')->assertJsonCount(0, 'data');
    }

    public function test_order_lifecycle_with_delivery_position(): void
    {
        Notification::fake();
        $o = $this->order();
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/orders')->assertOk()
            ->assertJsonPath('data.0.client.phone', '+22890000001')
            ->assertJsonPath('data.0.delivery.lat', 6.17);

        $this->postJson("/api/v1/pro/orders/{$o->reference}/ready")->assertStatus(409); // pas encore confirmée
        $this->postJson("/api/v1/pro/orders/{$o->reference}/confirm")->assertOk()->assertJsonPath('data.status', 'confirmed');
        Notification::assertSentTo($o->user, OrderUpdated::class);
        $this->postJson("/api/v1/pro/orders/{$o->reference}/ready")->assertOk()->assertJsonPath('data.status', 'ready');
        $this->postJson("/api/v1/pro/orders/{$o->reference}/complete")->assertOk()
            ->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.delivery', null); // B6 : position retirée de la vue
        $this->postJson("/api/v1/pro/orders/{$o->reference}/cancel")->assertStatus(409);
    }

    public function test_salon_cancelling_a_paid_order_owes_a_refund(): void
    {
        Notification::fake();
        $o = $this->order(['status' => 'confirmed', 'payment_mode' => 'online', 'payment_status' => 'paid']);
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/orders/{$o->reference}/cancel", ['reason' => 'Rupture chez le fournisseur'])->assertOk()
            ->assertJsonPath('data.status', 'cancelled')
            ->assertJsonPath('data.payment_status', 'refund_due');
        Notification::assertSentTo($o->user, OrderUpdated::class);
    }

    public function test_salon_can_write_to_the_client_of_an_order(): void
    {
        $o = $this->order();
        $foreign = $this->order([], Salon::factory()->approved()->create());
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/orders/{$o->reference}/conversation")->assertOk()
            ->assertJsonPath('data.client.name', 'Ama M.');
        $this->postJson("/api/v1/pro/orders/{$foreign->reference}/conversation")->assertNotFound(); // C2, B7
    }

    public function test_admin_sees_and_settles_order_refunds(): void
    {
        $o = $this->order(['status' => 'cancelled', 'payment_status' => 'refund_due']);
        Sanctum::actingAs(User::factory()->admin()->create());

        $this->getJson('/api/v1/admin/order-refunds')->assertOk()->assertJsonPath('data.0.reference', $o->reference);
        $this->postJson("/api/v1/admin/orders/{$o->reference}/refunded")->assertOk();
        $this->assertSame('refunded', $o->fresh()->payment_status);
        $this->postJson("/api/v1/admin/orders/{$o->reference}/refunded")->assertStatus(409);
    }
}
