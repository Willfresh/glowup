<?php

namespace Tests\Feature;

use App\Models\Booking;
use App\Models\Payment;
use App\Models\Salon;
use App\Models\Service;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Carbon;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * Paiement (risque R3 : webhook falsifié ou rejoué). Passerelle « fake » en test :
 * mêmes règles que les vraies (signature, montant, idempotence).
 */
class PaymentTest extends TestCase
{
    use RefreshDatabase;

    private User $client;

    private string $ref;

    protected function setUp(): void
    {
        parent::setUp();
        config(['glowup.payment_driver' => 'fake', 'glowup.fake_gateway_secret' => 'test-secret']);
        Carbon::setTestNow(Carbon::parse('2026-12-07 07:00:00', 'UTC'));

        $salon = Salon::factory()->approved()->withStandardHours()->create();
        $service = Service::factory()->for($salon)->create(['price' => 7500, 'duration_min' => 60]);
        $this->client = User::factory()->create();
        Sanctum::actingAs($this->client);

        $this->ref = $this->postJson('/api/v1/bookings', [
            'salon' => $salon->slug, 'service_id' => $service->id, 'starts_at' => '2026-12-08T10:00:00Z',
        ])->json('data.reference');
    }

    private function pay(array $body = ['method' => 'tmoney', 'phone' => '+22890000001'])
    {
        return $this->postJson("/api/v1/bookings/{$this->ref}/pay", $body);
    }

    private function webhook(array $payload, ?string $secret = 'test-secret')
    {
        $body = json_encode($payload);
        $headers = ['Content-Type' => 'application/json'];
        if ($secret) {
            $headers['X-Glowup-Signature'] = hash_hmac('sha256', $body, $secret);
        }

        return $this->call('POST', '/api/v1/webhooks/payments/fake', [], [], [], $this->transformHeadersToServerVars($headers), $body);
    }

    public function test_pay_creates_a_pending_payment_for_the_frozen_amount(): void
    {
        $res = $this->pay()->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.amount', 7500)
            ->assertJsonPath('data.method', 'tmoney');

        $this->assertNotEmpty($res->json('data.provider_ref'));
        $this->assertNotEmpty($res->json('data.instructions'));
    }

    public function test_card_is_not_open_yet_and_points_to_the_current_mobile_money_names(): void
    {
        config(['glowup.payment_driver' => 'live']);

        $this->pay(['method' => 'card', 'phone' => '+22890000001'])
            ->assertUnprocessable()
            ->assertJsonPath('message', 'Le paiement par carte arrive bientôt. Utilisez Mixx ou Flooz.');
    }

    public function test_pay_validates_method_and_phone(): void
    {
        $this->pay(['method' => 'bitcoin'])->assertUnprocessable()->assertJsonValidationErrors(['method']);
        $this->pay(['method' => 'flooz'])->assertUnprocessable()->assertJsonValidationErrors(['phone']);
    }

    public function test_only_owner_can_pay_and_only_pending_bookings(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $this->pay()->assertNotFound();

        Sanctum::actingAs($this->client);
        Booking::where('reference', $this->ref)->update(['status' => 'expired']);
        $this->pay()->assertStatus(409);
    }

    /** X3 (audit 01/12/2026) : la passerelle de démonstration ne sert jamais en production. */
    public function test_fake_gateway_is_disabled_in_production(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');
        $this->app['env'] = 'production';

        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500])->assertNotFound();
        $this->assertSame('pending_payment', Booking::where('reference', $this->ref)->value('status'));
        Payment::query()->delete();
        $this->pay()->assertStatus(503);
    }

    public function test_valid_webhook_confirms_booking(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');

        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500])->assertOk();

        $this->getJson("/api/v1/bookings/{$this->ref}")
            ->assertJsonPath('data.status', 'confirmed')
            ->assertJsonPath('data.payment_status', 'paid');
        $this->assertNotNull(Payment::first()->paid_at);
    }

    public function test_replayed_webhook_has_no_extra_effect(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');
        $payload = ['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500];

        $this->webhook($payload)->assertOk();
        $paidAt = Payment::first()->paid_at;
        Carbon::setTestNow(now()->addMinutes(5));
        $this->webhook($payload)->assertOk();

        $this->assertEquals($paidAt, Payment::first()->fresh()->paid_at);
        $this->assertSame(1, Payment::count());
    }

    public function test_forged_webhook_is_rejected(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');

        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500], 'wrong')->assertForbidden();
        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500], null)->assertForbidden();

        $this->assertSame('pending_payment', Booking::first()->status);
    }

    public function test_wrong_amount_does_not_confirm(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');

        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 100])->assertUnprocessable();

        $this->assertSame('pending_payment', Booking::first()->status);
        $this->assertSame('failed', Payment::first()->status);
    }

    public function test_failed_payment_keeps_booking_payable(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');
        $this->webhook(['provider_ref' => $providerRef, 'status' => 'failed', 'amount' => 7500])->assertOk();

        $this->assertSame('pending_payment', Booking::first()->status);
        $this->pay()->assertCreated(); // nouvelle tentative
    }

    public function test_payment_after_expiry_is_flagged_for_refund(): void
    {
        $providerRef = $this->pay()->json('data.provider_ref');
        Booking::where('reference', $this->ref)->update(['status' => 'expired']);

        $this->webhook(['provider_ref' => $providerRef, 'status' => 'succeeded', 'amount' => 7500])->assertOk();

        $booking = Booking::first();
        $this->assertSame('expired', $booking->status);
        $this->assertSame('refund_due', $booking->payment_status);
    }

    public function test_unknown_provider_reference_is_ignored_safely(): void
    {
        $this->webhook(['provider_ref' => 'nope', 'status' => 'succeeded', 'amount' => 7500])->assertNotFound();
    }

    public function test_retry_after_network_loss_reuses_the_pending_payment(): void
    {
        // U4 : la réponse s'est perdue, la cliente appuie à nouveau : pas de 2e demande.
        $first = $this->pay()->assertCreated()->json('data.id');
        $this->assertSame($first, $this->pay()->assertCreated()->json('data.id'));
        $this->assertSame(1, Payment::count());

        // Autre numéro ou autre moyen : c'est un nouveau paiement.
        $this->pay(['method' => 'flooz', 'phone' => '+22899000001'])->assertCreated();
        $this->assertSame(2, Payment::count());

        // Demande restée sans réponse plus de 2 minutes : on peut relancer.
        $this->travel(3)->minutes();
        $this->pay(['method' => 'flooz', 'phone' => '+22899000001'])->assertCreated();
        $this->assertSame(3, Payment::count());
    }

    public function test_paid_booking_cannot_be_paid_again(): void
    {
        $p = Payment::find($this->pay()->json('data.id'));
        $this->webhook(['provider_ref' => $p->provider_ref, 'status' => 'succeeded', 'amount' => 7500])->assertOk();

        $this->pay()->assertStatus(409);
    }

    public function test_second_successful_payment_is_flagged_without_breaking_the_booking(): void
    {
        $a = Payment::find($this->pay()->json('data.id'));
        $b = Payment::find($this->pay(['method' => 'flooz', 'phone' => '+22899000001'])->json('data.id'));
        $this->webhook(['provider_ref' => $a->provider_ref, 'status' => 'succeeded', 'amount' => 7500])->assertOk();
        $this->webhook(['provider_ref' => $b->provider_ref, 'status' => 'succeeded', 'amount' => 7500])->assertOk();

        // U5 : le RDV reste confirmé et payé ; le doublon est à rembourser.
        $booking = Booking::where('reference', $this->ref)->first();
        $this->assertSame(['confirmed', 'paid'], [$booking->status, $booking->payment_status]);
        $this->assertSame('duplicate', $b->fresh()->status);
    }
}
