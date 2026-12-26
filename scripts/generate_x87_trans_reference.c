#include <stdint.h>
#include <stdio.h>
#include <string.h>

typedef struct __attribute__((packed)) {
    uint64_t significand;
    uint16_t sign_exponent;
} ext80;

static unsigned exception_mask = 0x3f;

static uint64_t next_value(uint64_t *state)
{
    *state ^= *state << 13;
    *state ^= *state >> 7;
    *state ^= *state << 17;
    return *state;
}

static void print_ext(ext80 value)
{
    printf("%04x%016llx", value.sign_exponent, (unsigned long long)value.significand);
}

static void execute(unsigned op, unsigned rc, ext80 a, ext80 b)
{
    ext80 result = {0, 0};
    ext80 aux = {UINT64_C(0x8000000000000000), 0x3fff};
    uint16_t control = (uint16_t)(0x0340 | exception_mask | (rc << 10));
    uint16_t status;
    unsigned char environment[32];
    int binary = op == 1 || op == 3 || op == 9;
    int push = op == 2 || op == 11;
    __asm__ volatile("fninit; fldcw %0" : : "m"(control) : "memory");
    if (binary)
        __asm__ volatile("fldt %0" : : "m"(b) : "memory");
    __asm__ volatile("fldt %0; fnclex" : : "m"(a) : "memory");
    switch (op) {
        case 0: __asm__ volatile("f2xm1" : : : "memory"); break;
        case 1: __asm__ volatile("fyl2x" : : : "memory"); break;
        case 2: __asm__ volatile("fptan" : : : "memory"); break;
        case 3: __asm__ volatile("fpatan" : : : "memory"); break;
        case 9: __asm__ volatile("fyl2xp1" : : : "memory"); break;
        case 11: __asm__ volatile("fsincos" : : : "memory"); break;
        case 14: __asm__ volatile("fsin" : : : "memory"); break;
        case 15: __asm__ volatile("fcos" : : : "memory"); break;
    }
    __asm__ volatile("fnstsw %0" : "=am"(status) : : "memory");
    if (exception_mask != 0x3f)
        __asm__ volatile("fnstenv %0; fnclex" : "=m"(environment) : : "memory");
    if (push && !(status & 0x0400))
        __asm__ volatile("fstpt %0; fstpt %1" : "=m"(aux), "=m"(result) : : "memory");
    else
        __asm__ volatile("fstpt %0" : "=m"(result) : : "memory");
    printf("%x %x ", op, rc);
    print_ext(a);
    printf(" ");
    print_ext(b);
    printf(" ");
    print_ext(result);
    printf(" ");
    print_ext(aux);
    printf(" %02x %x %02x\n", status & 0x3f, !!(status & 0x0400), exception_mask);
}

int main(void)
{
    const unsigned ops[] = {0, 1, 2, 3, 9, 11, 14, 15};
    const ext80 edges[] = {
        {0, 0}, {0, 0x8000},
        {UINT64_C(0x8000000000000000), 0x3fff},
        {UINT64_C(0x8000000000000000), 0xbfff},
        {UINT64_C(0x8000000000000000), 0x3ffe},
        {UINT64_C(0x8000000000000000), 0xbffe},
        {UINT64_C(0x8000000000000000), 0x3ffd},
        {UINT64_C(0x8000000000000000), 0xbffd},
        {UINT64_C(0xc000000000000000), 0x3ffd},
        {UINT64_C(0xc000000000000000), 0xbffd},
        {UINT64_C(0xc90fdaa22168c235), 0x3fff},
        {UINT64_C(0x8000000000000000), 0x403e},
        {UINT64_C(0x8000000000000000), 0x7fff},
        {UINT64_C(0xc000000000000000), 0x7fff}
    };
    uint64_t random = UINT64_C(0x39da51c07fe24b81);
    for (unsigned op_idx = 0; op_idx < sizeof(ops) / sizeof(ops[0]); op_idx++) {
        unsigned op = ops[op_idx];
        for (unsigned rc = 0; rc < 4; rc++) {
            for (unsigned i = 0; i < sizeof(edges) / sizeof(edges[0]); i++) {
                ext80 b = {UINT64_C(0xa000000000000000), 0x3fff};
                if (op == 0 && (edges[i].sign_exponent & 0x7fff) >= 0x3fff &&
                    edges[i].significand != UINT64_C(0x8000000000000000))
                    continue;
                if (op == 0 && (edges[i].sign_exponent & 0x7fff) > 0x3fff)
                    continue;
                if (op == 9 && ((edges[i].sign_exponent & 0x7fff) > 0x3ffd ||
                    ((edges[i].sign_exponent & 0x7fff) == 0x3ffd &&
                     edges[i].significand > UINT64_C(0x8000000000000000))))
                    continue;
                execute(op, rc, edges[i], b);
            }
            for (unsigned i = 0; i < 24; i++) {
                ext80 a = {next_value(&random) | UINT64_C(0x8000000000000000),
                           (uint16_t)(0x3ffb + (i % 3))};
                ext80 b = {next_value(&random) | UINT64_C(0x8000000000000000),
                           (uint16_t)(0x3ffe + (i % 3))};
                if (op != 1 && op != 9)
                    a.sign_exponent |= (uint16_t)((i & 1) << 15);
                if (op == 9) {
                    a.sign_exponent = (uint16_t)(0x3ffb + (i % 2));
                    a.sign_exponent |= (uint16_t)((i & 1) << 15);
                }
                if (op == 3)
                    b.sign_exponent |= (uint16_t)(((i >> 1) & 1) << 15);
                execute(op, rc, a, b);
            }
        }
    }
    for (unsigned op_idx = 0; op_idx < sizeof(ops) / sizeof(ops[0]); op_idx++) {
        const int exponents[] = {-1000, -200, -91, -90, -40, -10, -3, -1, 0, 5, 10, 20, 30, 40, 50, 60, 62};
        unsigned op = ops[op_idx];
        for (unsigned rc = 0; rc < 4; rc++) {
            for (unsigned i = 0; i < sizeof(exponents) / sizeof(exponents[0]); i++) {
                int exponent = exponents[i];
                if (op == 0 && exponent >= 0)
                    continue;
                if (op == 9 && exponent >= -1)
                    continue;
                for (unsigned j = 0; j < 4; j++) {
                    ext80 a = {next_value(&random) | UINT64_C(0x8000000000000000),
                               (uint16_t)(16383 + exponent + ((j & 1) << 15))};
                    ext80 b = {next_value(&random) | UINT64_C(0x8000000000000000),
                               (uint16_t)(16383 + exponents[(i + j * 5) % 17] + (((j >> 1) & 1) << 15))};
                    if (op == 1)
                        a.sign_exponent &= 0x7fff;
                    if (op == 9 && (a.sign_exponent & 0x7fff) >= 0x3ffd)
                        a.significand = UINT64_C(0x8000000000000000);
                    execute(op, rc, a, b);
                }
            }
        }
    }
    const ext80 values[] = {
        {0, 0}, {0, 0x8000}, {1, 0}, {1, 0x8000},
        {UINT64_C(0x8000000000000000), 0x0001},
        {UINT64_C(0x8000000000000000), 0x3ffd},
        {UINT64_C(0x8000000000000000), 0xbffd},
        {UINT64_C(0x8000000000000000), 0x3ffe},
        {UINT64_C(0xffffffffffffffff), 0x3ffe},
        {UINT64_C(0x8000000000000000), 0x3fff},
        {UINT64_C(0x8000000000000001), 0x3fff},
        {UINT64_C(0x8000000000000000), 0xbfff},
        {UINT64_C(0x8000000000000000), 0x4000},
        {UINT64_C(0x8000000000000000), 0x7fff},
        {UINT64_C(0x8000000000000000), 0xffff},
        {UINT64_C(0xc000000000000001), 0x7fff},
        {UINT64_C(0x8000000000000001), 0x7fff}
    };
    const unsigned binary_ops[] = {1, 3, 9};
    for (unsigned k = 0; k < sizeof(binary_ops) / sizeof(binary_ops[0]); k++) {
        for (unsigned rc = 0; rc < 4; rc++) {
            for (unsigned i = 0; i < sizeof(values) / sizeof(values[0]); i++) {
                if (binary_ops[k] == 9 && (values[i].sign_exponent & 0x7fff) >= 0x3ffd &&
                    (values[i].sign_exponent & 0x7fff) != 0x7fff)
                    continue;
                for (unsigned j = 0; j < sizeof(values) / sizeof(values[0]); j++)
                    execute(binary_ops[k], rc, values[i], values[j]);
            }
        }
    }
    const unsigned unary_ops[] = {0, 2, 11, 14, 15};
    for (unsigned k = 0; k < sizeof(unary_ops) / sizeof(unary_ops[0]); k++) {
        for (unsigned rc = 0; rc < 4; rc++) {
            for (unsigned i = 0; i < sizeof(values) / sizeof(values[0]); i++) {
                if (unary_ops[k] == 0 && (values[i].sign_exponent & 0x7fff) > 0x3ffe)
                    continue;
                ext80 b = {UINT64_C(0xa000000000000000), 0x3fff};
                execute(unary_ops[k], rc, values[i], b);
            }
        }
    }
    const struct {
        unsigned op;
        unsigned mask;
        ext80 a;
        ext80 b;
    } unmasked[] = {
        {1, 0x37, {UINT64_C(0x8000000000000000), 0x4001},
                  {UINT64_C(0xffffffffffffffff), 0x7ffe}},
        {1, 0x2f, {UINT64_C(0x8000000000000001), 0x3fff},
                  {UINT64_C(0x8000000000000000), 0x0001}},
        {9, 0x2f, {UINT64_C(0x8000000000000000), 0x3ffd},
                  {UINT64_C(0x8000000000000000), 0x0001}},
        {3, 0x2f, {UINT64_C(0x8000000000000000), 0x3fff},
                  {UINT64_C(0x8000000000000000), 0x0001}},
        {1, 0x3d, {UINT64_C(0x8000000000000000), 0x3ffe}, {1, 0}},
        {1, 0x1f, {UINT64_C(0xc000000000000000), 0x3fff},
                  {UINT64_C(0x8000000000000000), 0x3fff}}
    };
    for (unsigned i = 0; i < sizeof(unmasked) / sizeof(unmasked[0]); i++) {
        exception_mask = unmasked[i].mask;
        for (unsigned rc = 0; rc < 4; rc++)
            execute(unmasked[i].op, rc, unmasked[i].a, unmasked[i].b);
    }
    __asm__ volatile("fninit" : : : "memory");
    return 0;
}
