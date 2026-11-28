<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Review;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use App\Notifications\NewReview;
use App\Notifications\ReviewReplied;
use App\Notifications\ReviewRequest;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Notification;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Avis clients (risques V1 à V7). « Maintenant » = lundi 7/12/2026 07:00 à Lomé. */
class ReviewsTest extends TestCase
{
    use RefreshDatabase;

    private Salon $salon;

    private User $client;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->salon = Salon::factory()->approved()->create();
        $this->client = User::factory()->create(['name' => 'Ama Mensah', 'phone' => '+22890000001']);
    }

    private function booking(array $attrs = [], ?User $user = null): Booking
    {
        $service = Service::factory()->for($this->salon)->create();
        $starts = Carbon::parse($attrs['starts_at'] ?? '2026-12-05 10:00:00', 'UTC');
        unset($attrs['starts_at']);

        return Booking::forceCreate(array_merge([
            'reference' => 'GU'.Str::upper(Str::random(6)),
            'user_id' => ($user ?? $this->client)->id,
            'salon_id' => $this->salon->id,
            'service_id' => $service->id,
            'starts_at' => $starts,
            'ends_at' => $starts->copy()->addHour(),
            'price' => 5000,
            'status' => 'completed',
            'payment_status' => 'paid',
        ], $attrs));
    }

    private function review(Booking $b, array $body = ['rating' => 5, 'comment' => 'Tresses impeccables, très à l\'heure.'])
    {
        return $this->postJson("/api/v1/bookings/{$b->reference}/review", $body);
    }

    // ---------- Laisser un avis (V1, V2, V7) ----------

    public function test_client_reviews_a_completed_booking_and_rating_is_recalculated(): void
    {
        Notification::fake();
        $b = $this->booking();
        Sanctum::actingAs($this->client);

        $this->review($b)->assertCreated()
            ->assertJsonPath('data.rating', 5)
            ->assertJsonPath('data.author', 'Ama M.');

        $this->assertSame(5.0, (float) $this->salon->fresh()->rating_avg);
        $this->assertSame(1, $this->salon->fresh()->rating_count);
        Notification::assertSentTo($this->salon->owner, NewReview::class);

        // Deuxième avis d'une autre cliente : moyenne 4,0.
        $other = User::factory()->create();
        Sanctum::actingAs($other);
        $this->review($this->booking([], $other), ['rating' => 3])->assertCreated();
        $this->assertSame(4.0, (float) $this->salon->fresh()->rating_avg);
        $this->assertSame(2, $this->salon->fresh()->rating_count);
    }

    public function test_only_completed_own_bookings_once_and_within_30_days(): void
    {
        Sanctum::actingAs($this->client);

        $this->review($this->booking(['status' => 'confirmed', 'starts_at' => '2026-12-09 10:00:00']))->assertStatus(422);
        $this->review($this->booking(['status' => 'no_show']))->assertStatus(422);
        $this->review($this->booking(['status' => 'cancelled', 'payment_status' => 'refund_due']))->assertStatus(422);
        $this->review($this->booking(['starts_at' => '2026-10-20 10:00:00']))->assertStatus(422); // plus de 30 jours

        $someoneElse = $this->booking([], User::factory()->create());
        $this->review($someoneElse)->assertNotFound();

        $b = $this->booking();
        $this->review($b)->assertCreated();
        $this->review($b)->assertStatus(409);
    }

    public function test_review_validation(): void
    {
        Sanctum::actingAs($this->client);
        $b = $this->booking();

        $this->review($b, ['rating' => 6])->assertJsonValidationErrors('rating');
        $this->review($b, ['rating' => 0])->assertJsonValidationErrors('rating');
        $this->review($b, ['rating' => 4, 'comment' => str_repeat('a', 1001)])->assertJsonValidationErrors('comment');
    }

    public function test_booking_says_whether_it_can_be_reviewed(): void
    {
        $b = $this->booking();
        Sanctum::actingAs($this->client);

        $this->getJson("/api/v1/bookings/{$b->reference}")->assertJsonPath('data.can_review', true)->assertJsonPath('data.review', null);
        $this->review($b, ['rating' => 4]);
        $this->getJson("/api/v1/bookings/{$b->reference}")->assertJsonPath('data.can_review', false)->assertJsonPath('data.review.rating', 4);
    }

    public function test_marking_completed_asks_the_client_for_a_review(): void
    {
        Notification::fake();
        $b = $this->booking(['status' => 'confirmed', 'starts_at' => '2026-12-07 06:00:00']);
        Sanctum::actingAs($this->salon->owner);

        $this->postJson("/api/v1/pro/bookings/{$b->reference}/complete")->assertOk();

        Notification::assertSentTo($this->client, ReviewRequest::class);
    }

    // ---------- Lecture publique (V6) ----------

    public function test_public_reviews_show_first_name_and_initial_only(): void
    {
        $b = $this->booking();
        Review::forceCreate(['booking_id' => $b->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 5, 'comment' => 'Super']);
        Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 1, 'status' => 'hidden']);

        $res = $this->getJson("/api/v1/salons/{$this->salon->slug}/reviews")->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.author', 'Ama M.')
            ->assertJsonPath('data.0.comment', 'Super');
        $this->assertStringNotContainsString('Mensah', $res->getContent());
        $this->assertStringNotContainsString('+22890000001', $res->getContent());
    }

    // ---------- Réponse et signalement du salon (V4) ----------

    public function test_salon_replies_to_a_review_of_its_own_salon(): void
    {
        Notification::fake();
        $r = Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 3]);
        $foreign = Review::forceCreate(['booking_id' => Booking::forceCreate(array_merge($this->booking()->only(['user_id', 'service_id', 'starts_at', 'ends_at', 'price', 'status', 'payment_status']), ['reference' => 'GUOTHER1', 'salon_id' => Salon::factory()->create()->id]))->id, 'user_id' => $this->client->id, 'salon_id' => Salon::factory()->create()->id, 'rating' => 2]);
        Sanctum::actingAs($this->salon->owner);

        $this->getJson('/api/v1/pro/reviews')->assertOk()->assertJsonCount(1, 'data');
        $this->postJson("/api/v1/pro/reviews/{$r->id}/reply", ['reply' => 'Merci, à bientôt !'])->assertOk()
            ->assertJsonPath('data.reply', 'Merci, à bientôt !');
        $this->postJson("/api/v1/pro/reviews/{$foreign->id}/reply", ['reply' => 'Merci beaucoup'])->assertNotFound();

        Notification::assertSentTo($this->client, ReviewReplied::class);
        $this->getJson("/api/v1/salons/{$this->salon->slug}/reviews")->assertJsonPath('data.0.reply', 'Merci, à bientôt !');
    }

    public function test_salon_cannot_delete_but_can_report_a_review(): void
    {
        $r = Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 1, 'comment' => 'Nul']);
        Sanctum::actingAs($this->salon->owner);

        // Aucune route de suppression pour le salon.
        $this->assertContains($this->deleteJson("/api/v1/pro/reviews/{$r->id}")->status(), [404, 405]);
        $this->assertDatabaseHas('reviews', ['id' => $r->id]);
        $this->postJson("/api/v1/reviews/{$r->id}/report")->assertJsonValidationErrors('reason');
        $this->postJson("/api/v1/reviews/{$r->id}/report", ['reason' => 'Cette cliente n\'est jamais venue.'])->assertNoContent();

        $r->refresh();
        $this->assertNotNull($r->reported_at);
        $this->assertSame('visible', $r->status); // reste visible tant que l'admin n'a pas tranché
    }

    // ---------- Modération admin (V3, V5) ----------

    public function test_admin_hides_reported_review_and_rating_is_recalculated(): void
    {
        $admin = User::factory()->admin()->create();
        $good = Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 5]);
        $bad = Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 1, 'comment' => 'Insultes', 'reported_at' => now(), 'report_reason' => 'Propos injurieux']);
        app(\App\Services\ReviewService::class)->recalculate($this->salon);
        $this->assertSame(3.0, (float) $this->salon->fresh()->rating_avg);
        Sanctum::actingAs($admin);

        $this->getJson('/api/v1/admin/reviews?status=reported')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.report_reason', 'Propos injurieux');

        $this->postJson("/api/v1/admin/reviews/{$bad->id}/hide")->assertJsonValidationErrors('reason');
        $this->postJson("/api/v1/admin/reviews/{$bad->id}/hide", ['reason' => 'Contenu injurieux'])->assertOk()
            ->assertJsonPath('data.status', 'hidden');

        $this->assertSame(5.0, (float) $this->salon->fresh()->rating_avg);
        $this->assertSame(1, $this->salon->fresh()->rating_count);
        $this->assertDatabaseHas('admin_logs', ['action' => 'review.hide', 'subject_id' => $bad->id]);

        $this->postJson("/api/v1/admin/reviews/{$bad->id}/restore")->assertOk()->assertJsonPath('data.status', 'visible');
        $this->assertSame(2, $this->salon->fresh()->rating_count);

        $this->postJson("/api/v1/admin/reviews/{$good->id}/dismiss")->assertOk();
        $this->assertNull($good->fresh()->reported_at);
    }

    public function test_non_admin_cannot_moderate(): void
    {
        $r = Review::forceCreate(['booking_id' => $this->booking()->id, 'user_id' => $this->client->id, 'salon_id' => $this->salon->id, 'rating' => 1]);
        Sanctum::actingAs($this->salon->owner);

        $this->postJson("/api/v1/admin/reviews/{$r->id}/hide", ['reason' => 'Je n\'aime pas'])->assertForbidden();
    }
}
