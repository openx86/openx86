// Generate native x87 load-conversion results and exception flags.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static uint64_t state = UINT64_C(0x418af53d9b721e06);

static uint64_t random_bits(void) {
    state ^= state << 13;
    state ^= state >> 7;
    state ^= state << 17;
    return state;
}

int main(int argc, char **argv) {
    static const uint64_t edges32[] = {
        0, 0x80000000, 1, 0x007fffff, 0x00800000, 0x3f800000,
        0x7f800000, 0x7fc00123, 0x7f800123, 0xff800123
    };
    static const uint64_t edges64[] = {
        0, UINT64_C(0x8000000000000000), 1, UINT64_C(0x000fffffffffffff),
        UINT64_C(0x0010000000000000), UINT64_C(0x3ff0000000000000),
        UINT64_C(0x7ff0000000000000), UINT64_C(0x7ff8000000000123),
        UINT64_C(0x7ff0000000000123), UINT64_C(0xfff0000000000123)
    };
    unsigned count = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 0) : 64;
    for (unsigned i = 0; i < count; ++i) for (unsigned op = 0; op < 2; ++op) {
        uint64_t input = i < 10 ? (op ? edges64[i] : edges32[i]) : random_bits();
        uint32_t input32 = (uint32_t)input;
        ext80 result;
        uint16_t status;
        __asm__ volatile("fninit");
        if (op) __asm__ volatile("fldl %0" : : "m"(input) : "st");
        else __asm__ volatile("flds %0" : : "m"(input32) : "st");
        __asm__ volatile("fnstsw %0; fstpt %1; fninit" : "=m"(status), "=m"(result) : : "st");
        printf("%02x%04x%016llx%04x%016llx\n", op, status & 0x3f,
               (unsigned long long)(op ? input : input32), result.sign_exponent,
               (unsigned long long)result.significand);
    }
    return 0;
}
