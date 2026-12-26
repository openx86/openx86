// Probe unmasked x87 store completion using non-waiting status and reset instructions.
#include <stdint.h>
#include <stdio.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

int main(void) {
    static const struct {
        ext80 source;
        uint16_t control;
        unsigned integer;
    } cases[] = {
        {{UINT64_C(0xc000000000000000), 0x3fff}, 0x035f, 1},
        {{UINT64_C(0x8000000000000000), 0x7fff}, 0x037e, 1},
        {{UINT64_C(0x8000000000000000), 0x407f}, 0x0377, 0},
        {{UINT64_C(0x8000000000000000), 0x3f80}, 0x036f, 0},
        {{UINT64_C(0x8000000000000001), 0x3fff}, 0x035f, 0}
    };
    for (unsigned i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        uint32_t result = 0xaaaaaaaa;
        uint16_t status;
        __asm__ volatile("fninit; fldt %0; fldcw %1" : : "m"(cases[i].source), "m"(cases[i].control) : "st");
        if (cases[i].integer)
            __asm__ volatile("fistpl %0" : "+m"(result) : : "st");
        else
            __asm__ volatile("fstps %0" : "+m"(result) : : "st");
        __asm__ volatile("fnstsw %0; fninit" : "=m"(status));
        printf("%u %08x %04x\n", i, result, status);
    }
    static const struct {
        ext80 a;
        ext80 b;
        uint16_t control;
    } arithmetic[] = {
        {{UINT64_C(0x8000000000000000), 0x7ffe}, {UINT64_C(0x8000000000000000), 0x4000}, 0x0377},
        {{UINT64_C(0x8000000000000000), 0x0001}, {UINT64_C(0x8000000000000000), 0x3ffe}, 0x036f},
        {{UINT64_C(0x8000000000000001), 0x0001}, {UINT64_C(0x8000000000000001), 0x3ffe}, 0x036f}
    };
    for (unsigned i = 0; i < sizeof(arithmetic) / sizeof(arithmetic[0]); ++i) {
        unsigned char image[512] __attribute__((aligned(16)));
        ext80 result;
        uint16_t status;
        __asm__ volatile("fninit; fldt %1; fldt %2; fldcw %3; fmulp; fxsave %0; fninit"
                         : "=m"(image) : "m"(arithmetic[i].a), "m"(arithmetic[i].b),
                           "m"(arithmetic[i].control) : "st");
        __builtin_memcpy(&status, image + 2, sizeof(status));
        __builtin_memcpy(&result, image + 32, sizeof(result));
        printf("mul %u %04x:%016llx %04x\n", i, result.sign_exponent,
               (unsigned long long)result.significand, status);
    }
    return 0;
}
