<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Message;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\NewMessage;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Messagerie cliente ↔ salon (CONCEPTION §16, risques C1 à C6). */
class MessagingTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    private User $owner;

    private Salon $salon;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001']);
        $this->owner = User::factory()->salonOwner()->create();
        $this->salon = Salon::factory()->approved()->create(['user_id' => $this->owner->id, 'name' => 'Maison Akossiwa', 'phone' => '+22891000000']);
    }

    private function openAsClient(): int
    {
        Sanctum::actingAs($this->client);

        return $this->postJson("/api/v1/salons/{$this->salon->slug}/conversation")->assertOk()->json('data.id');
    }

    public function test_client_opens_one_conversation_per_salon_and_writes(): void
    {
        Notification::fake();
        $id = $this->openAsClient();
        $this->assertSame($id, $this->postJson("/api/v1/salons/{$this->salon->slug}/conversation")->json('data.id'));

        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => '  Bonjour, vous faites les locks ?  '])
            ->assertCreated()
            ->assertJsonPath('data.body', 'Bonjour, vous faites les locks ?')
            ->assertJsonPath('data.mine', true);

        $this->getJson('/api/v1/conversations')->assertOk()
            ->assertJsonPath('data.0.salon.name', 'Maison Akossiwa')
            ->assertJsonPath('data.0.last_message.body', 'Bonjour, vous faites les locks ?')
            ->assertJsonPath('data.0.unread', 0);

        Notification::assertSentTo($this->owner, NewMessage::class);
    }

    public function test_salon_sees_and_answers_and_unread_counts_follow(): void
    {
        $id = $this->openAsClient();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Bonjour !']);
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Vous êtes ouverts samedi ?']);

        Sanctum::actingAs($this->owner);
        $this->getJson('/api/v1/pro/conversations/unread-count')->assertJsonPath('data.count', 2);
        $this->getJson('/api/v1/pro/conversations')->assertOk()
            ->assertJsonPath('data.0.client.name', 'Ama M.') // C5 : pas de nom complet ni de téléphone sans RDV
            ->assertJsonPath('data.0.client.phone', null)
            ->assertJsonPath('data.0.unread', 2);

        $this->getJson("/api/v1/pro/conversations/{$id}/messages")->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonPath('data.0.mine', false);
        $this->postJson("/api/v1/pro/conversations/{$id}/read")->assertNoContent();
        $this->getJson('/api/v1/pro/conversations/unread-count')->assertJsonPath('data.count', 0);

        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['body' => 'Oui, de 8h30 à 20h.'])->assertCreated();

        Sanctum::actingAs($this->client);
        $this->getJson('/api/v1/conversations/unread-count')->assertJsonPath('data.count', 1);
        // Messages après un identifiant : pour l'actualisation de l'écran ouvert.
        $all = $this->getJson("/api/v1/conversations/{$id}/messages")->json('data');
        $this->getJson("/api/v1/conversations/{$id}/messages?after={$all[1]['id']}")
            ->assertJsonCount(1, 'data')->assertJsonPath('data.0.body', 'Oui, de 8h30 à 20h.');
    }

    public function test_salon_sees_client_details_once_she_has_booked(): void
    {
        $id = $this->openAsClient();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Bonjour']);
        $service = Service::factory()->for($this->salon)->create();
        Booking::forceCreate([
            'reference' => 'GU'.Str::upper(Str::random(6)), 'user_id' => $this->client->id, 'salon_id' => $this->salon->id,
            'service_id' => $service->id, 'starts_at' => now()->addDay(), 'ends_at' => now()->addDay()->addHour(),
            'price' => 5000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);

        Sanctum::actingAs($this->owner);
        $this->getJson('/api/v1/pro/conversations')
            ->assertJsonPath('data.0.client.name', 'Ama Mensah')
            ->assertJsonPath('data.0.client.phone', '+22890000001');
    }

    public function test_strangers_cannot_read_or_write(): void
    {
        $id = $this->openAsClient();

        Sanctum::actingAs(User::factory()->create());
        $this->getJson("/api/v1/conversations/{$id}/messages")->assertNotFound();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Coucou'])->assertNotFound();

        $otherOwner = User::factory()->salonOwner()->create();
        Salon::factory()->approved()->create(['user_id' => $otherOwner->id]);
        Sanctum::actingAs($otherOwner);
        $this->getJson("/api/v1/pro/conversations/{$id}/messages")->assertNotFound();
    }

    public function test_salon_can_only_reply_or_write_to_its_own_clients(): void
    {
        Sanctum::actingAs($this->owner);
        // C2 : pas de conversation créée par le salon vers une inconnue.
        $this->postJson("/api/v1/pro/clients/{$this->client->id}/conversation")->assertForbidden();

        $service = Service::factory()->for($this->salon)->create();
        $booking = Booking::forceCreate([
            'reference' => 'GUABC123', 'user_id' => $this->client->id, 'salon_id' => $this->salon->id,
            'service_id' => $service->id, 'starts_at' => now()->addDay(), 'ends_at' => now()->addDay()->addHour(),
            'price' => 5000, 'status' => 'confirmed', 'payment_status' => 'paid',
        ]);
        // Cliente qui a réservé : le salon peut lui écrire au sujet de son RDV.
        $id = $this->postJson("/api/v1/pro/bookings/{$booking->reference}/conversation")->assertOk()->json('data.id');
        $this->postJson("/api/v1/pro/conversations/{$id}/messages", ['body' => 'Pensez à venir 10 min avant.', 'booking' => 'GUABC123'])
            ->assertCreated()->assertJsonPath('data.booking', 'GUABC123');
    }

    public function test_messages_are_validated_and_rate_limited(): void
    {
        $id = $this->openAsClient();

        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => '   '])->assertUnprocessable();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => str_repeat('a', 1001)])->assertUnprocessable();
        // Référence d'un RDV qui n'est pas le sien : refusée.
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'ok', 'booking' => 'GUXXXXXX'])->assertUnprocessable();

        for ($i = 0; $i < 30; $i++) {
            $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => "Message {$i}"]);
        }
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Encore'])->assertStatus(429);
    }

    public function test_no_new_conversation_with_hidden_salon(): void
    {
        $pending = Salon::factory()->create();
        Sanctum::actingAs($this->client);

        $this->postJson("/api/v1/salons/{$pending->slug}/conversation")->assertNotFound();
    }

    public function test_push_does_not_reveal_message_text(): void
    {
        $id = $this->openAsClient();
        $this->postJson("/api/v1/conversations/{$id}/messages", ['body' => 'Mon code est 1234']);

        $n = $this->owner->notifications()->first();
        $this->assertNotNull($n);
        $push = (new NewMessage(Message::first()))->toPush($this->owner);
        $this->assertStringNotContainsString('1234', $push['title'].$push['body']);
        $this->assertSame('/pro/messages/'.$id, $push['data']['link']);
    }
}
