// Generate x87 arithmetic reference vectors on an x86 host.
// Compile with cc -O2 scripts/generate_x87_reference.c -o /tmp/x87-reference.
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static uint64_t random_state = UINT64_C(0x32ab89d74e1168c5);

static uint64_t next_random(void) {
    random_state ^= random_state << 13;
    random_state ^= random_state >> 7;
    random_state ^= random_state << 17;
    return random_state;
}

static ext80 operand(unsigned index) {
    static const unsigned exponents[] = {
        1, 2, 63, 16382, 16383, 16384, 16446, 32765, 32766
    };
    static const ext80 edges[] = {
        {UINT64_C(0x0000000000000000), 0x0000},
        {UINT64_C(0x0000000000000000), 0x8000},
        {UINT64_C(0x8000000000000000), 0x3fff},
        {UINT64_C(0x8000000000000000), 0xbfff},
        {UINT64_C(0x8000000000000000), 0x7fff},
        {UINT64_C(0x8000000000000000), 0xffff},
        {UINT64_C(0xc000000000000123), 0x7fff},
        {UINT64_C(0xc000000000000456), 0xffff},
        {UINT64_C(0x8000000000000123), 0x7fff},
        {UINT64_C(0x8000000000000456), 0xffff},
        {UINT64_C(0x0000000000000001), 0x0000},
        {UINT64_C(0x7fffffffffffffff), 0x8000},
        {UINT64_C(0x8000000000000000), 0x0000},
        {UINT64_C(0x4000000000000000), 0x3fff},
        {UINT64_C(0x0000000000000000), 0x3fff},
        {UINT64_C(0x0000000000000001), 0x7fff},
        {UINT64_C(0xffffffffffffffff), 0x7ffe},
        {UINT64_C(0x8000000000000000), 0x0001},
    };
    ext80 value;
    if (index < sizeof(edges) / sizeof(edges[0]))
        return edges[index];
    value.significand = next_random() | (UINT64_C(1) << 63);
    unsigned exponent = index % 3 == 0
        ? exponents[(index / 3) % (sizeof(exponents) / sizeof(exponents[0]))]
        : 16383 + (int)(next_random() % 129) - 64;
    value.sign_exponent = (uint16_t)(exponent | ((next_random() & 1) << 15));
    return value;
}

static ext80 calculate(ext80 a, ext80 b, unsigned op, uint16_t control, uint16_t *status) {
    ext80 result;
    unsigned char image[512] __attribute__((aligned(16)));
    __asm__ volatile("fninit; fldcw %0; fldt %1; fldt %2"
                     : : "m"(control), "m"(a), "m"(b) : "st");
    switch (op) {
        case 0: __asm__ volatile("faddp" : : : "st"); break;
        case 1: __asm__ volatile("fsubrp" : : : "st"); break;
        case 2: __asm__ volatile("fmulp" : : : "st"); break;
        default: __asm__ volatile("fdivrp" : : : "st"); break;
    }
    __asm__ volatile("fxsave %0; fninit" : "=m"(image) : : "st");
    __builtin_memcpy(status, image + 2, sizeof(*status));
    __builtin_memcpy(&result, image + 32, sizeof(result));
    return result;
}

static ext80 calculate_scale_remainder(ext80 a, ext80 b, unsigned op, uint16_t control, uint16_t *status) {
    ext80 result;
    unsigned char image[512] __attribute__((aligned(16)));
    __asm__ volatile("fninit; fldcw %0; fldt %1; fldt %2"
                     : : "m"(control), "m"(b), "m"(a) : "st");
    if (op == 0)
        __asm__ volatile("fprem" : : : "st");
    else if (op == 1)
        __asm__ volatile("fprem1" : : : "st");
    else
        __asm__ volatile("fscale" : : : "st");
    __asm__ volatile("fxsave %0; fninit" : "=m"(image) : : "st");
    memcpy(status, image + 2, sizeof(*status));
    memcpy(&result, image + 32, sizeof(result));
    return result;
}

int main(int argc, char **argv) {
    unsigned samples = argc > 1 ? (unsigned)strtoul(argv[1], NULL, 0) : 64;
    int edges = argc > 2 && (strcmp(argv[2], "edges") == 0 || strcmp(argv[2], "unmasked_edges") == 0);
    int unmasked = argc > 2 && (strcmp(argv[2], "unmasked") == 0 || strcmp(argv[2], "unmasked_edges") == 0);
    const unsigned precision[] = {0, 2, 3};
    if (argc > 2 && (strcmp(argv[2], "scale_rem") == 0 || strcmp(argv[2], "scale_rem_mask") == 0)) {
        unsigned mask = 0x3f;
        if (strcmp(argv[2], "scale_rem_mask") == 0) {
            if (argc < 4 || (mask = (unsigned)strtoul(argv[3], NULL, 16)) > 0x3f) {
                fprintf(stderr, "Expected a six-bit hexadecimal exception mask\n");
                return 1;
            }
        }
        for (unsigned i = 0; i < samples; ++i) {
            ext80 a = operand(i);
            ext80 b = operand(i < 18 ? (i * 7 + 3) % 18 : i + 1);
            for (unsigned p = 0; p < 3; ++p) {
                for (unsigned rc = 0; rc < 4; ++rc) {
                    for (unsigned op = 0; op < 3; ++op) {
                        uint16_t status;
                        uint16_t control = (uint16_t)(0x0040 | mask | (precision[p] << 8) | (rc << 10));
                        ext80 result = calculate_scale_remainder(a, b, op, control, &status);
                        printf("%02x%02x%04x%04x%016llx%04x%016llx%04x%016llx\n",
                               op | ((~mask & 0x3f) << 2), (precision[p] << 2) | rc, status & 0x473f,
                               a.sign_exponent, (unsigned long long)a.significand,
                               b.sign_exponent, (unsigned long long)b.significand,
                               result.sign_exponent, (unsigned long long)result.significand);
                    }
                }
            }
        }
        return 0;
    }
    for (unsigned i = 0; i < samples; ++i) {
        ext80 a = operand(edges ? i / 18 : i);
        ext80 b = operand(edges ? i % 18 : i + 1);
        for (unsigned p = 0; p < 3; ++p) {
            for (unsigned rc = 0; rc < 4; ++rc) {
                for (unsigned op = 0; op < 4; ++op) {
                    for (unsigned m = 0; m < (unmasked ? 2u : 1u); ++m) {
                        unsigned mask = unmasked ? (m ? 0x2f : 0x37) : 0x3f;
                        uint16_t control = (uint16_t)(0x0040 | mask | (precision[p] << 8) | (rc << 10));
                        uint16_t status;
                        ext80 result = calculate(a, b, op, control, &status);
                        printf("%02x%02x%04x%04x%016llx%04x%016llx%04x%016llx\n",
                               op | (unmasked ? mask << 2 : 0),
                               (unmasked ? 0x80 : 0) | (precision[p] << 2) | rc, status & 0x23f,
                               a.sign_exponent, (unsigned long long)a.significand,
                               b.sign_exponent, (unsigned long long)b.significand,
                               result.sign_exponent, (unsigned long long)result.significand);
                    }
                }
            }
        }
    }
    return 0;
}
