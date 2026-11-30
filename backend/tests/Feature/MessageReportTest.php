<?php

namespace Tests\Feature;

use App\Models\Conversation;
use App\Models\Message;
use App\Models\Salon;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Signalement de messages et modération (CONCEPTION §17, risques M1, M2). */
class MessageReportTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    private User $owner;

    private Conversation $conversation;

    private Message $fromSalon;

    private Message $fromClient;

    protected function setUp(): void
    {
        parent::setUp();
        $this->client = User::factory()->create();
        $this->owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->create(['user_id' => $this->owner->id]);
        $this->conversation = Conversation::create(['user_id' => $this->client->id, 'salon_id' => $salon->id, 'last_message_at' => now()]);
        $this->fromClient = $this->conversation->messages()->create(['sender_id' => $this->client->id, 'side' => 'client', 'body' => 'Bonjour', 'created_at' => now()]);
        $this->fromSalon = $this->conversation->messages()->create(['sender_id' => $this->owner->id, 'side' => 'salon', 'body' => 'Envoyez 5 000 F sur ce numéro pour réserver', 'created_at' => now()]);
    }

    private function report(Message $m, array $body = ['reason' => 'Demande d\'argent hors de GlowUp'])
    {
        return $this->postJson("/api/v1/conversations/{$this->conversation->id}/messages/{$m->id}/report", $body);
    }

    public function test_client_reports_a_received_message_once(): void
    {
        Sanctum::actingAs($this->client);

        $this->report($this->fromSalon)->assertOk()->assertJsonPath('data.reported', true);
        // M2 : une seule fois, et jamais ses propres messages.
        $this->report($this->fromSalon)->assertStatus(409);
        $this->report($this->fromClient)->assertStatus(403);
        // Le message reste lisible tant que l'admin n'a pas tranché.
        $this->getJson("/api/v1/conversations/{$this->conversation->id}/messages")
            ->assertJsonPath('data.1.body', 'Envoyez 5 000 F sur ce numéro pour réserver');
    }

    public function test_salon_can_report_a_client_message(): void
    {
        Sanctum::actingAs($this->owner);

        $this->postJson("/api/v1/pro/conversations/{$this->conversation->id}/messages/{$this->fromClient->id}/report", ['reason' => 'Insultes'])
            ->assertOk();
        $this->assertNotNull($this->fromClient->fresh()->reported_at);
    }

    public function test_strangers_cannot_report(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $this->report($this->fromSalon)->assertNotFound();
    }

    public function test_admin_hides_a_reported_message_or_dismisses_the_report(): void
    {
        Sanctum::actingAs($this->client);
        $this->report($this->fromSalon);

        $admin = User::factory()->admin()->create();
        Sanctum::actingAs($admin);
        $this->getJson('/api/v1/admin/stats')->assertJsonPath('data.messages_reported', 1);
        $this->getJson('/api/v1/admin/messages')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.body', 'Envoyez 5 000 F sur ce numéro pour réserver')
            ->assertJsonPath('data.0.report_reason', 'Demande d\'argent hors de GlowUp')
            ->assertJsonPath('data.0.sender.side', 'salon');

        $this->postJson("/api/v1/admin/messages/{$this->fromSalon->id}/hide")->assertOk();
        $this->getJson('/api/v1/admin/messages')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/admin/logs')->assertJsonPath('data.0.action', 'message.hide');

        // M1 : la cliente voit que le message a été retiré par la modération.
        Sanctum::actingAs($this->client);
        $this->getJson("/api/v1/conversations/{$this->conversation->id}/messages")
            ->assertJsonPath('data.1.hidden', true)
            ->assertJsonPath('data.1.body', 'Message retiré par la modération.');

        // Signalement infondé : le message reste.
        Sanctum::actingAs($this->owner);
        $this->postJson("/api/v1/pro/conversations/{$this->conversation->id}/messages/{$this->fromClient->id}/report", ['reason' => 'test']);
        Sanctum::actingAs($admin);
        $this->postJson("/api/v1/admin/messages/{$this->fromClient->id}/dismiss")->assertOk();
        $this->assertNull($this->fromClient->fresh()->hidden_at);
    }
}
