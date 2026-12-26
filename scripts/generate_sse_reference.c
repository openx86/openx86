// Generate binary32 result vectors using native x86 SSE instructions.
// Build on x86 with: cc -O2 -msse2 -fno-fast-math -frounding-math this.c -o generator
// Redirect stdout to tb/cpu/pipeline/stage_5_exu/sse_fp_reference.hex.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <xmmintrin.h>
#include <emmintrin.h>

static uint32_t state = 0x4f583836u;

static uint32_t next_word(void)
{
    state ^= state << 13;
    state ^= state >> 17;
    state ^= state << 5;
    return state;
}

static uint32_t evaluate(unsigned op, uint32_t a, uint32_t b)
{
    __m128 x = _mm_castsi128_ps(_mm_cvtsi32_si128((int)a));
    __m128 y = _mm_castsi128_ps(_mm_cvtsi32_si128((int)b));
    __m128 z;
    switch (op) {
    case 0: z = _mm_add_ss(x, y); break;
    case 1: z = _mm_sub_ss(x, y); break;
    case 2: z = _mm_mul_ss(x, y); break;
    case 3: z = _mm_div_ss(x, y); break;
    case 4: z = _mm_sqrt_ss(y); break;
    case 5: z = _mm_min_ss(x, y); break;
    case 6: z = _mm_max_ss(x, y); break;
    case 7: return (uint32_t)_mm_cvtss_si32(y);
    case 8: return (uint32_t)_mm_cvttss_si32(y);
    case 9: z = _mm_cvtsi32_ss(x, (int)a); break;
    default: return 0;
    }
    return (uint32_t)_mm_cvtsi128_si32(_mm_castps_si128(z));
}

int main(int argc, char **argv)
{
    static const uint32_t pairs[][2] = {
        {0x00000000u, 0x80000000u}, {0x80000000u, 0x00000000u},
        {0x3f800000u, 0x3f800000u}, {0x3f800000u, 0xbf800000u},
        {0x3f800000u, 0x33800000u}, {0x3f800001u, 0x33800000u},
        {0x00800000u, 0x3f000000u}, {0x00000001u, 0x00000002u},
        {0x007fffffu, 0x00800000u}, {0x00800000u, 0x3f800001u},
        {0x7f7fffffu, 0x40000000u}, {0xff7fffffu, 0x40000000u},
        {0x3f800000u, 0x40400000u}, {0x40000000u, 0x40400000u},
        {0x3f800000u, 0x00000000u}, {0x00000000u, 0x00000000u},
        {0x7f800000u, 0xff800000u}, {0x7f800000u, 0x00000000u},
        {0x7fc12345u, 0x3f800000u}, {0x3f800000u, 0x7fc12345u},
        {0x7f812345u, 0x3f800000u}, {0x3f800000u, 0x7f812345u},
        {0x00000001u, 0x7f800000u}, {0x3f000000u, 0xbf000000u},
        {0x3fc00000u, 0x40200000u}, {0x40600000u, 0xc0600000u},
        {0x01000001u, 0x4effffffu}, {0xfeffffffu, 0xcf000000u},
        {0x7fffffffu, 0x4f000000u}, {0x80000000u, 0xbf800000u},
        {0x3f800000u, 0x00000001u}, {0x80000001u, 0x00000001u}
    };
    uint32_t values[4096][2];
    unsigned count = sizeof(pairs) / sizeof(pairs[0]);
    unsigned total = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 10) : 64u;
    unsigned saved = _mm_getcsr();
    int with_status = argc > 2 && strcmp(argv[2], "status") == 0;
    if (total < count || total > 4096u)
        return 2;
    for (unsigned i = 0; i < count; ++i) {
        values[i][0] = pairs[i][0];
        values[i][1] = pairs[i][1];
    }
    for (unsigned i = count; i < total; ++i) {
        values[i][0] = next_word();
        values[i][1] = next_word();
    }
    for (unsigned mode = 0; mode < 16; ++mode) {
        unsigned csr = 0x1f80u | ((mode & 3u) << 13) |
                       ((mode & 4u) << 4) | ((mode & 8u) << 12);
        for (unsigned i = 0; i < total; ++i) {
            for (unsigned op = 0; op < 10; ++op) {
                _mm_setcsr(csr);
                uint32_t result = evaluate(op, values[i][0], values[i][1]);
                __asm__ volatile ("" : "+r" (result) : : "memory");
                unsigned status = _mm_getcsr() & 0x3fu;
                if (with_status)
                    printf("%02x", status);
                printf("%02x%08x%08x%08x%08x\n", op, csr, values[i][0], values[i][1], result);
            }
        }
    }
    _mm_setcsr(saved);
    return 0;
}
