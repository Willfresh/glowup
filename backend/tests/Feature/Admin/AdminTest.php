<?php

namespace Tests\Feature\Admin;

use App\Models\Booking;
use App\Models\Payment;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Illuminate\Support\Str;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Espace admin (risques A1 à A7). « Maintenant » = lundi 7/12/2026 07:00 à Lomé. */
class AdminTest extends TestCase
{
    use RefreshDatabase;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));
        $this->admin = User::factory()->admin()->create();
    }

    private function pendingSalon(bool $complete = true): Salon
    {
        $salon = $complete ? Salon::factory()->withStandardHours()->create() : Salon::factory()->create();
        if ($complete) {
            Service::factory()->for($salon)->create();
        }

        return $salon;
    }

    private function booking(Salon $salon, array $attrs = []): Booking
    {
        $service = $salon->services()->first() ?? Service::factory()->for($salon)->create(['price' => 5000]);
        $starts = Carbon::parse($attrs['starts_at'] ?? '2026-12-08 10:00:00', 'UTC');
        unset($attrs['starts_at']);

        return Booking::forceCreate(array_merge([
            'reference' => 'GU'.Str::upper(Str::random(6)),
            'user_id' => User::factory()->create()->id,
            'salon_id' => $salon->id,
            'service_id' => $service->id,
            'starts_at' => $starts,
            'ends_at' => $starts->copy()->addHour(),
            'price' => 5000,
            'status' => 'confirmed',
            'payment_status' => 'paid',
        ], $attrs));
    }

    // ---------- A1 : accès ----------

    public function test_only_active_admins_reach_admin_space(): void
    {
        $this->getJson('/api/v1/admin/stats')->assertUnauthorized();

        Sanctum::actingAs(User::factory()->create());
        $this->getJson('/api/v1/admin/stats')->assertForbidden();

        Sanctum::actingAs(User::factory()->salonOwner()->create());
        $this->getJson('/api/v1/admin/stats')->assertForbidden();

        $suspended = User::factory()->admin()->create();
        $suspended->forceFill(['status' => 'suspended'])->save();
        Sanctum::actingAs($suspended);
        $this->getJson('/api/v1/admin/stats')->assertForbidden();
    }

    // ---------- Tableau de bord ----------

    public function test_stats(): void
    {
        $this->pendingSalon();
        $approved = Salon::factory()->approved()->create();
        $this->booking($approved, ['starts_at' => '2026-12-07 10:00:00']);
        $this->booking($approved, ['starts_at' => '2026-12-03 10:00:00', 'status' => 'completed']);
        $this->booking($approved, ['starts_at' => '2026-12-09 10:00:00', 'status' => 'cancelled', 'payment_status' => 'refund_due']);
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/stats')->assertOk()
            ->assertJsonPath('data.salons.pending', 1)
            ->assertJsonPath('data.salons.approved', 1)
            ->assertJsonPath('data.bookings.today', 1)
            ->assertJsonPath('data.bookings.month', 2)
            ->assertJsonPath('data.revenue.month', 10000)
            ->assertJsonPath('data.refunds_due.count', 1)
            ->assertJsonPath('data.refunds_due.amount', 5000);
    }

    // ---------- Salons ----------

    public function test_salon_queue_filters_by_status_and_search(): void
    {
        $this->pendingSalon()->update(['name' => 'Studio Éléa']);
        $this->pendingSalon()->update(['name' => 'Autre salon']);
        Salon::factory()->approved()->create();
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/salons?status=pending')->assertOk()
            ->assertJsonCount(2, 'data')
            ->assertJsonStructure(['data' => [['id', 'name', 'status', 'owner' => ['name', 'phone', 'email'], 'services_count']]]);
        $this->getJson('/api/v1/admin/salons?status=pending&q=elea')->assertJsonCount(1, 'data'); // sans accent
        $this->getJson('/api/v1/admin/salons')->assertJsonCount(3, 'data');
    }

    public function test_salon_detail_includes_hidden_data(): void
    {
        $salon = $this->pendingSalon();
        Sanctum::actingAs($this->admin);

        $this->getJson("/api/v1/admin/salons/{$salon->id}")->assertOk()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.owner.email', $salon->owner->email)
            ->assertJsonCount(6, 'data.opening_hours')
            ->assertJsonCount(1, 'data.services');
    }

    public function test_approve_makes_salon_public_and_is_logged(): void
    {
        $salon = $this->pendingSalon();
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/salons/{$salon->id}/approve")->assertOk()
            ->assertJsonPath('data.status', 'approved');

        $this->assertNotNull($salon->fresh()->approved_at);
        $this->getJson("/api/v1/salons/{$salon->slug}")->assertOk();
        $this->assertDatabaseHas('admin_logs', [
            'admin_id' => $this->admin->id, 'action' => 'salon.approve', 'subject_id' => $salon->id,
        ]);
    }

    public function test_cannot_approve_an_empty_salon(): void
    {
        $salon = $this->pendingSalon(complete: false);
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/salons/{$salon->id}/approve")
            ->assertStatus(422)
            ->assertJsonPath('message', fn ($m) => str_contains($m, 'prestation') && str_contains($m, 'horaires'));
        $this->assertSame('pending', $salon->fresh()->status);
    }

    public function test_reject_requires_a_reason_shown_to_the_owner(): void
    {
        $salon = $this->pendingSalon();
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/salons/{$salon->id}/reject")->assertJsonValidationErrors('reason');
        $this->postJson("/api/v1/admin/salons/{$salon->id}/reject", ['reason' => 'Ajoutez des photos du salon.'])
            ->assertOk()->assertJsonPath('data.status', 'rejected');

        Sanctum::actingAs($salon->owner);
        $this->getJson('/api/v1/pro/salon')->assertJsonPath('data.rejection_reason', 'Ajoutez des photos du salon.');
    }

    public function test_suspend_hides_salon_and_reports_upcoming_bookings_then_reactivate(): void
    {
        $salon = Salon::factory()->approved()->withStandardHours()->create();
        $this->booking($salon);
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/salons/{$salon->id}/suspend")->assertJsonValidationErrors('reason');
        $this->postJson("/api/v1/admin/salons/{$salon->id}/suspend", ['reason' => 'Plaintes répétées'])
            ->assertOk()
            ->assertJsonPath('data.status', 'suspended')
            ->assertJsonPath('meta.upcoming_bookings', 1);
        $this->getJson("/api/v1/salons/{$salon->slug}")->assertNotFound();

        $this->postJson("/api/v1/admin/salons/{$salon->id}/reactivate")->assertOk()
            ->assertJsonPath('data.status', 'approved');
    }

    public function test_invalid_transitions_are_refused(): void
    {
        $approved = Salon::factory()->approved()->create();
        $pending = $this->pendingSalon();
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/salons/{$approved->id}/reject", ['reason' => 'x x x'])->assertStatus(409);
        $this->postJson("/api/v1/admin/salons/{$pending->id}/suspend", ['reason' => 'x x x'])->assertStatus(409);
        $this->postJson("/api/v1/admin/salons/{$pending->id}/reactivate")->assertStatus(409);
    }

    // ---------- Comptes ----------

    public function test_users_list_and_search(): void
    {
        User::factory()->create(['name' => 'Kossi Mensah', 'phone' => '+22891234567']);
        User::factory()->salonOwner()->create();
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/users?q=kossi')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.phone', '+22891234567');
        $this->getJson('/api/v1/admin/users?role=salon')->assertJsonCount(1, 'data');
    }

    public function test_suspending_a_user_revokes_sessions_and_blocks_login(): void
    {
        $user = User::factory()->create(['email' => 'k@glowup.test', 'password' => 'secret123']);
        $user->createToken('mobile');
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/users/{$user->id}/suspend", ['reason' => 'Fraude au paiement'])
            ->assertOk()->assertJsonPath('data.status', 'suspended');
        $this->assertSame(0, $user->tokens()->count());
        $this->assertDatabaseHas('admin_logs', ['action' => 'user.suspend', 'subject_id' => $user->id]);

        $this->postJson('/api/v1/auth/login', ['login' => 'k@glowup.test', 'password' => 'secret123'])->assertForbidden();

        $this->postJson("/api/v1/admin/users/{$user->id}/reactivate")->assertOk()->assertJsonPath('data.status', 'active');
    }

    public function test_admin_cannot_suspend_self_or_another_admin(): void
    {
        $other = User::factory()->admin()->create();
        Sanctum::actingAs($this->admin);

        $this->postJson("/api/v1/admin/users/{$this->admin->id}/suspend", ['reason' => 'test test'])->assertForbidden();
        $this->postJson("/api/v1/admin/users/{$other->id}/suspend", ['reason' => 'test test'])->assertForbidden();
    }

    // ---------- Remboursements ----------

    public function test_refunds_list_and_mark_refunded_once(): void
    {
        $salon = Salon::factory()->approved()->create();
        $due = $this->booking($salon, ['status' => 'cancelled', 'payment_status' => 'refund_due']);
        $paid = $this->booking($salon);
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/refunds')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.reference', $due->reference)
            ->assertJsonStructure(['data' => [['client' => ['name', 'phone'], 'salon' => ['name']]]]);

        $this->postJson("/api/v1/admin/bookings/{$due->reference}/refunded", ['note' => 'T-Money réf. 8841'])
            ->assertOk()->assertJsonPath('data.payment_status', 'refunded');
        $this->postJson("/api/v1/admin/bookings/{$due->reference}/refunded")->assertStatus(409);
        $this->postJson("/api/v1/admin/bookings/{$paid->reference}/refunded")->assertStatus(409);

        $this->getJson('/api/v1/admin/refunds')->assertJsonCount(0, 'data');
        $this->getJson('/api/v1/admin/logs')->assertOk()
            ->assertJsonPath('data.0.action', 'booking.refunded')
            ->assertJsonPath('data.0.details.note', 'T-Money réf. 8841')
            ->assertJsonPath('data.0.admin.name', $this->admin->name);
    }

    public function test_duplicate_payments_are_listed_and_marked_refunded(): void
    {
        // U5 : un RDV payé deux fois (réseau faible) : le doublon apparaît à rembourser.
        $booking = $this->booking(Salon::factory()->approved()->create());
        $dup = Payment::forceCreate([
            'booking_id' => $booking->id, 'provider' => 'fake', 'amount' => $booking->price, 'status' => 'duplicate',
            'provider_ref' => 'FAKE-DUP-1', 'paid_at' => now(), 'payload' => ['method' => 'flooz'],
        ]);
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/stats')->assertJsonPath('data.duplicate_payments.count', 1);
        $this->getJson('/api/v1/admin/duplicate-payments')->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $dup->id)
            ->assertJsonPath('data.0.booking.reference', $booking->reference)
            ->assertJsonPath('data.0.method', 'flooz');

        $this->postJson("/api/v1/admin/payments/{$dup->id}/refunded", ['note' => 'Flooz réf. 77'])
            ->assertOk()->assertJsonPath('data.status', 'refunded');
        $this->postJson("/api/v1/admin/payments/{$dup->id}/refunded")->assertStatus(409);
        $this->getJson('/api/v1/admin/duplicate-payments')->assertJsonCount(0, 'data');
        $this->assertSame('paid', $booking->fresh()->payment_status); // le RDV, lui, reste payé
        $this->getJson('/api/v1/admin/logs')->assertJsonPath('data.0.action', 'payment.refunded');
    }

    public function test_deleted_accounts_and_salons_are_listed_but_not_actionable(): void
    {
        $gone = User::factory()->create(['name' => User::DELETED_NAME, 'phone' => null, 'email' => null]);
        $gone->forceFill(['status' => 'deleted'])->save();
        $salon = Salon::factory()->create();
        $salon->forceFill(['status' => 'deleted'])->save();
        Sanctum::actingAs($this->admin);

        $this->getJson('/api/v1/admin/users?status=deleted')->assertOk()->assertJsonPath('data.0.status', 'deleted');
        $this->getJson('/api/v1/admin/salons?status=deleted')->assertOk()->assertJsonPath('data.0.status', 'deleted');
        $this->postJson("/api/v1/admin/users/{$gone->id}/suspend", ['reason' => 'Test de suspension'])->assertStatus(409);
        $this->postJson("/api/v1/admin/salons/{$salon->id}/approve")->assertStatus(409);
    }
}
