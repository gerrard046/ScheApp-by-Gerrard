<?php

namespace Tests\Feature;

use Tests\TestCase;

class ExampleTest extends TestCase
{
    /**
     * Halaman depan sengaja redirect ke daftar jadwal (lihat routes/web.php).
     */
    public function test_the_root_redirects_to_schedules(): void
    {
        $response = $this->get('/');

        $response->assertRedirect('/schedules');
    }

    /**
     * Halaman login harus bisa diakses tamu.
     */
    public function test_the_login_page_returns_a_successful_response(): void
    {
        $response = $this->get('/login');

        $response->assertStatus(200);
    }
}
