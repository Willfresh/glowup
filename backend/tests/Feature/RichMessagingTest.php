<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Product;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\NewMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Messagerie haut de gamme (CONCEPTION §20, risques H1 à H6). */
class RichMessagingTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    private User $owner;

    private Salon $salon;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('public');
        // Lundi 7 décembre, 10:00 à Lomé (UTC+0) : salon ouvert (09:00–18:00).
        Carbon::setTestNow(Carbon::parse('2026-12-07 10:00:00', 'UTC'));
        $this->client = User::factory()->create(['name' => 'Ama Mensah']);
        $this->owner = User::factory()->salonOwner()->create();
        $this->salon = Salon::factory()->approved()->withStandardHours()->create(['user_id' => $this->owner->id, 'name' => 'Maison Akossiwa']);
    }

    private function open(): int
    {
        Sanctum::actingAs($this->client);

        return $this->postJson("/api/v1/salons/{$this->salon->slug}/conversation")->assertOk()->json('data.id');
    }

    public function test_photo_message_with_or_without_text(): void
    {
        $id = $this->open();
        $res = $this->post("/api/v1/conversations/{$id}/messages", ['image' => UploadedFile::fake()->image('modele.jpg', 1200, 1600)], ['Accept' => 'application/json'])
            ->assertCreated()
            ->assertJsonPath('data.kind', 'photo')
            ->assertJsonPath('data.body', null);
        $this->assertNotNull($res->json('data.photo'));
        $this->assertNotNull($res->json('data.photo_thumb'));

        $this->post("/api/v1/conversations/{$id}/messages", ['body' => 'Comme ça ?', 'image' => UploadedFile::fake()->image('b.png')], ['Accept' => 'application/json'])
            ->assertCreated()->assertJsonPath('data.body', 'Comme ça ?');

        // Liste : l'aperçu d'une photo sans texte se lit.
        $this->getJson('/api/v1/conversations')->assertJsonPath('data.0.last_message.body', 'Comme ça ?');
    }

    public function test_h1_only_reasonable_images(): void
    {
        $id = $this->open();
        $this->post("/api/v1/conversations/{$id}/messages", ['image' => UploadedFile::fake()->create('virus.pdf', 100, 'application/pdf')], ['Accept' => 'application/json'])
            ->assertStatus(422);
        $this->post("/api/v1/conversations/{$id}/messages", ['image' => UploadedFile::fake()->image('big.jpg')->size(6000)], ['Accept' => 'application/json'])
            ->assertStatus(422);
        // Ni texte ni photo ni carte : refusé.
        $this->postJson("/api/v1/conversations/{$id}/messages", [])->assertStatus(422);
    }

    public function test_read_status_follows_the_other_side(): void
    {
        $id = $this->open();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Bonjour']);
        $this->getJson("/api/v1/conversations/{$id}/messages")
            ->assertJsonPath('data.0.read', false)
            ->assertJsonPath('meta.other_read_id', 0);

        Sanctum::actingAs($this->owner);
        $this->postJson("/api/v1/pro/conversations/{$id}/read")->assertNoContent();

        Sanctum::actingAs($this->client);
        $this->getJson("/api/v1/conversations/{$id}/messages")->assertJsonPath('data.0.read', true);
    }

    public function test_service_and_product_cards_h3(): void
    {
        $service = Service::factory()->for($this->salon)->create(['name' => 'Tresses box braids', 'price' => 15000]);
        $product = Product::factory()->for($this->salon)->create(['name' => 'Beurre de karité']);
        $other = Salon::factory()->approved()->create();
        $foreign = Service::factory()->for($other)->create();
        $foreignProduct = Product::factory()->for($other)->create();

        $id = $this->open();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['service_id' => $service->id, 'body' => 'Celle-ci ?'])
            ->assertCreated()
            ->assertJsonPath('data.kind', 'service')
            ->assertJsonPath('data.service.name', 'Tresses box braids')
            ->assertJsonPath('data.service.price', 15000);
        $this->postJson("/api/v1/conversations/{$id}/messages", ['product_id' => $product->id])
            ->assertCreated()->assertJsonPath('data.product.name', 'Beurre de karité');

        $this->postJson("/api/v1/conversations/{$id}/messages", ['service_id' => $foreign->id])->assertStatus(422);
        $this->postJson("/api/v1/conversations/{$id}/messages", ['product_id' => $foreignProduct->id])->assertStatus(422);
    }

    public function test_salon_proposes_a_slot_h4(): void
    {
        $service = Service::factory()->for($this->salon)->create();
        $id = $this->open();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Vous avez de la place demain ?']);

        Sanctum::actingAs($this->owner);
        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['service_id' => $service->id, 'slot_at' => '2026-12-08T14:00:00Z', 'body' => 'Demain 14 h ?'])
            ->assertCreated()
            ->assertJsonPath('data.kind', 'slot')
            ->assertJsonPath('data.slot.starts_at', '2026-12-08T14:00:00Z')
            ->assertJsonPath('data.slot.service_id', $service->id);

        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['service_id' => $service->id, 'slot_at' => '2026-12-06T14:00:00Z'])->assertStatus(422);
        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['service_id' => $service->id, 'slot_at' => '2027-03-01T14:00:00Z'])->assertStatus(422);

        // Une cliente ne propose pas de créneau.
        Sanctum::actingAs($this->client);
        $this->postJson("/api/v1/conversations/{$id}/messages", ['service_id' => $service->id, 'slot_at' => '2026-12-08T14:00:00Z'])
            ->assertCreated()->assertJsonPath('data.kind', 'service');
    }

    public function test_away_message_when_closed_once_per_12h_h5(): void
    {
        Notification::fake();
        Carbon::setTestNow(Carbon::parse('2026-12-07 21:00:00', 'UTC')); // fermé
        $this->salon->forceFill(['away_message' => 'Nous sommes fermés, réponse demain matin.'])->save();
        $id = $this->open();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Bonsoir'])->assertCreated();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Vous êtes là ?'])->assertCreated();

        $rows = $this->getJson("/api/v1/conversations/{$id}/messages")->json('data');
        $auto = array_values(array_filter($rows, fn ($m) => $m['kind'] === 'auto'));
        $this->assertCount(1, $auto);
        $this->assertSame('Nous sommes fermés, réponse demain matin.', $auto[0]['body']);
        Notification::assertNotSentTo($this->client, NewMessage::class);

        // Pendant les heures d'ouverture : rien d'automatique.
        Carbon::setTestNow(Carbon::parse('2026-12-08 10:00:00', 'UTC'));
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Re-bonjour']);
        $this->assertCount(1, array_filter($this->getJson("/api/v1/conversations/{$id}/messages")->json('data'), fn ($m) => $m['kind'] === 'auto'));
    }

    public function test_archive_and_mute_h6(): void
    {
        Notification::fake();
        $id = $this->open();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Bonjour']);

        $this->postJson("/api/v1/conversations/{$id}/archive", ['archived' => true])->assertOk()->assertJsonPath('data.archived', true);
        $this->getJson('/api/v1/conversations')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/conversations?archived=1')->assertJsonCount(1, 'data');

        $this->postJson("/api/v1/conversations/{$id}/mute", ['muted' => true])->assertOk()->assertJsonPath('data.muted', true);

        Sanctum::actingAs($this->owner);
        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['body' => 'Bonjour Ama !'])->assertCreated();
        Notification::assertNotSentTo($this->client, NewMessage::class); // sourdine

        // Un message reçu la désarchive ; les non-lus restent comptés.
        Sanctum::actingAs($this->client);
        $this->getJson('/api/v1/conversations')->assertJsonCount(1, 'data')->assertJsonPath('data.0.unread', 1);
        $this->getJson('/api/v1/conversations/unread-count')->assertJsonPath('data.count', 1);
    }

    public function test_quick_replies_for_the_salon(): void
    {
        Sanctum::actingAs($this->owner);
        $defaults = $this->getJson('/api/v1/pro/quick-replies')->assertOk()->json('data');
        $this->assertNotEmpty($defaults);

        $this->putJson('/api/v1/pro/quick-replies', ['replies' => ['Oui, c\'est disponible.', '  Apportez vos mèches.  ']])
            ->assertOk()->assertJsonPath('data.1', 'Apportez vos mèches.');
        $this->putJson('/api/v1/pro/quick-replies', ['replies' => array_fill(0, 11, 'x')])->assertStatus(422);
        $this->putJson('/api/v1/pro/quick-replies', ['replies' => [str_repeat('a', 201)]])->assertStatus(422);

        Sanctum::actingAs($this->client);
        $this->getJson('/api/v1/pro/quick-replies')->assertForbidden();
    }

    public function test_response_time_on_the_salon_page(): void
    {
        $this->getJson("/api/v1/salons/{$this->salon->slug}")->assertJsonPath('data.response_minutes', null);

        foreach ([20, 40, 90] as $i => $delay) {
            $u = User::factory()->create();
            $c = Conversation::create(['user_id' => $u->id, 'salon_id' => $this->salon->id]);
            $at = Carbon::parse('2026-12-01 10:00:00', 'UTC')->addDays($i);
            $c->messages()->create(['sender_id' => $u->id, 'side' => 'client', 'kind' => 'text', 'body' => 'Bonjour', 'created_at' => $at]);
            $c->messages()->create(['sender_id' => $this->owner->id, 'side' => 'salon', 'kind' => 'text', 'body' => 'Oui', 'created_at' => $at->copy()->addMinutes($delay)]);
        }
        cache()->flush();
        $this->getJson("/api/v1/salons/{$this->salon->slug}")->assertJsonPath('data.response_minutes', 40);
    }
}
