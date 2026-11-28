<?php

namespace Tests\Feature\Pro;

use App\Models\Salon;
use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;

/** Mon salon : création, modification, images (risques S1, S2, S7, S8). */
class ProSalonTest extends ProTestCase
{
    public function test_guest_and_client_cannot_access_pro_space(): void
    {
        $this->getJson('/api/v1/pro/salon')->assertUnauthorized();

        Sanctum::actingAs(User::factory()->create());
        $this->getJson('/api/v1/pro/salon')->assertForbidden();
    }

    public function test_suspended_owner_is_refused(): void
    {
        $this->owner->forceFill(['status' => 'suspended'])->save();
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/salon')->assertForbidden();
    }

    public function test_owner_reads_own_salon_with_private_fields(): void
    {
        $this->salon->services()->create(['name' => 'Ancienne coupe', 'price' => 2000, 'duration_min' => 30, 'is_active' => false]);
        Sanctum::actingAs($this->owner);

        $this->getJson('/api/v1/pro/salon')->assertOk()
            ->assertJsonPath('data.slug', $this->salon->slug)
            ->assertJsonPath('data.status', 'approved')
            ->assertJsonPath('data.seats', 2)
            ->assertJsonCount(6, 'data.opening_hours')
            ->assertJsonPath('data.services.0.is_active', false); // les prestations masquées sont listées
    }

    public function test_owner_without_salon_gets_null_then_creates_one_pending(): void
    {
        $pro = User::factory()->salonOwner()->create();
        Sanctum::actingAs($pro);

        $this->getJson('/api/v1/pro/salon')->assertOk()->assertJsonPath('data', null);

        $res = $this->postJson('/api/v1/pro/salon', [
            'name' => 'Studio Éléa',
            'type' => 'institut',
            'city' => 'Lomé',
            'district' => 'Tokoin',
            'phone' => '+228 90 11 22 33',
            'seats' => 3,
            'status' => 'approved',        // S2 : ignoré
            'rating_avg' => 5,             // S2 : ignoré
        ])->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.slug', 'studio-elea')
            ->assertJsonPath('data.phone', '+22890112233');

        $this->assertSame(0.0, (float) Salon::where('slug', 'studio-elea')->value('rating_avg'));
        $this->assertSame($pro->id, Salon::where('slug', $res->json('data.slug'))->value('user_id'));

        // Un seul salon par compte.
        $this->postJson('/api/v1/pro/salon', ['name' => 'Second', 'type' => 'barbier', 'city' => 'Lomé'])->assertStatus(409);
        // Invisible du public tant qu'il n'est pas validé (R4).
        $this->getJson('/api/v1/salons/studio-elea')->assertNotFound();
    }

    public function test_slug_stays_unique(): void
    {
        Salon::factory()->create(['slug' => 'studio-elea']);
        Sanctum::actingAs(User::factory()->salonOwner()->create());

        $this->postJson('/api/v1/pro/salon', ['name' => 'Studio Elea', 'type' => 'institut', 'city' => 'Lomé'])
            ->assertCreated()
            ->assertJsonPath('data.slug', 'studio-elea-2');
    }

    public function test_creation_is_validated(): void
    {
        Sanctum::actingAs(User::factory()->salonOwner()->create());

        $this->postJson('/api/v1/pro/salon', ['name' => '', 'type' => 'garage', 'city' => '', 'seats' => 0])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['name', 'type', 'city', 'seats']);
    }

    public function test_owner_updates_salon_but_not_its_status_or_slug(): void
    {
        Sanctum::actingAs($this->owner);
        $slug = $this->salon->slug;

        $this->patchJson('/api/v1/pro/salon', [
            'name' => 'Nouveau nom',
            'description' => 'Tresses, nattes et soins.',
            'seats' => 4,
            'latitude' => 6.13,
            'longitude' => 1.22,
            'status' => 'approved',
            'slug' => 'pirate',
        ])->assertOk()
            ->assertJsonPath('data.name', 'Nouveau nom')
            ->assertJsonPath('data.seats', 4)
            ->assertJsonPath('data.slug', $slug); // l'URL publique ne change pas

        $this->salon->refresh();
        $this->assertSame('approved', $this->salon->status);
        $this->assertSame($slug, $this->salon->slug);
    }

    public function test_rejected_salon_goes_back_to_review_after_edit(): void
    {
        $this->salon->forceFill(['status' => 'rejected', 'rejection_reason' => 'Photos manquantes'])->save();
        Sanctum::actingAs($this->owner);

        $this->patchJson('/api/v1/pro/salon', ['description' => 'Avec photos maintenant'])
            ->assertOk()
            ->assertJsonPath('data.status', 'pending');
    }

    public function test_cover_and_gallery_upload(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->owner);

        $cover = $this->postJson('/api/v1/pro/salon/cover', ['image' => UploadedFile::fake()->image('../../evil.jpg', 1200, 800)])
            ->assertOk()->json('data.cover');
        $this->assertNotNull($cover);
        $path = $this->salon->fresh()->cover;
        $this->assertStringStartsWith('salons/'.$this->salon->id.'/', $path);
        $this->assertStringNotContainsString('evil', $path); // nom généré (S8)
        Storage::disk('public')->assertExists($path);

        $photo = $this->postJson('/api/v1/pro/salon/photos', ['image' => UploadedFile::fake()->image('a.png')])
            ->assertCreated()->json('data');
        $this->assertCount(1, $this->salon->photos()->get());

        $this->deleteJson('/api/v1/pro/salon/photos/'.$photo['id'])->assertNoContent();
        $this->assertCount(0, $this->salon->photos()->get());
    }

    public function test_upload_rejects_non_images_and_huge_files(): void
    {
        Storage::fake('public');
        Sanctum::actingAs($this->owner);

        $this->postJson('/api/v1/pro/salon/cover', ['image' => UploadedFile::fake()->create('x.php', 10, 'application/x-php')])
            ->assertJsonValidationErrors('image');
        $this->postJson('/api/v1/pro/salon/cover', ['image' => UploadedFile::fake()->image('big.jpg')->size(6000)])
            ->assertJsonValidationErrors('image');
    }

    public function test_cannot_delete_photo_of_another_salon(): void
    {
        $other = Salon::factory()->create();
        $photo = $other->photos()->create(['path' => 'x.jpg', 'position' => 0]);
        Sanctum::actingAs($this->owner);

        $this->deleteJson('/api/v1/pro/salon/photos/'.$photo->id)->assertNotFound();
        $this->assertDatabaseHas('salon_photos', ['id' => $photo->id]);
    }
}
