<?php

namespace Tests\Feature;

use App\Models\Salon;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** Vignettes légères pour les listes : économie de données mobiles (CONCEPTION §15, U3). */
class ThumbnailsTest extends TestCase
{
    use RefreshDatabase;

    public function test_uploaded_cover_gets_a_small_thumbnail_used_by_lists(): void
    {
        Storage::fake('public');
        $owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->create(['user_id' => $owner->id]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/pro/salon/cover', ['image' => UploadedFile::fake()->image('c.jpg', 1600, 1200)])->assertOk();

        $cover = $salon->fresh()->cover;
        $thumb = 'thumbs/'.preg_replace('/\.\w+$/', '.jpg', $cover);
        Storage::disk('public')->assertExists($thumb);
        [$w, $h] = getimagesize(Storage::disk('public')->path($thumb));
        $this->assertSame([640, 480], [$w, $h]);
        $this->assertLessThan(Storage::disk('public')->size($cover), Storage::disk('public')->size($thumb));

        $item = $this->getJson('/api/v1/salons')->json('data.0');
        $this->assertStringEndsWith($thumb, $item['cover_thumb']);
        $this->assertStringEndsWith($cover, $item['cover']);
    }

    public function test_gallery_photos_get_thumbnails_too(): void
    {
        Storage::fake('public');
        $owner = User::factory()->salonOwner()->create();
        $salon = Salon::factory()->approved()->create(['user_id' => $owner->id]);
        Sanctum::actingAs($owner);

        $this->postJson('/api/v1/pro/salon/photos', ['image' => UploadedFile::fake()->image('p.png', 1200, 1600)])->assertCreated();

        $res = $this->getJson("/api/v1/salons/{$salon->slug}")->assertOk();
        $this->assertCount(1, $res->json('data.photo_thumbs'));
        $this->assertStringContainsString('/thumbs/', $res->json('data.photo_thumbs.0'));
    }

    public function test_small_or_external_images_are_used_as_is(): void
    {
        Storage::fake('public');
        Salon::factory()->approved()->create(['cover' => 'https://exemple.test/photo.jpg']);

        $this->getJson('/api/v1/salons')->assertJsonPath('data.0.cover_thumb', 'https://exemple.test/photo.jpg');
    }

    public function test_command_builds_missing_thumbnails_for_existing_photos(): void
    {
        Storage::fake('public');
        $file = UploadedFile::fake()->image('old.jpg', 1000, 1000);
        Storage::disk('public')->putFileAs('demo', $file, 'old.jpg');
        Salon::factory()->approved()->create(['cover' => 'demo/old.jpg']);

        $this->artisan('media:thumbs')->assertSuccessful();

        Storage::disk('public')->assertExists('thumbs/demo/old.jpg');
    }
}
