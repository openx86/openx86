// ============================================================================
// Copyright (c) 2026 Chang Wei
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
// ----------------------------------------------------------------------------
// File        : emu_cycle_capture.cpp
// Description : Compressed cycle checkpoints and memory change recording
// ============================================================================

#include <svdpi.h>
#include <zlib.h>

#include <algorithm>
#include <cctype>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <memory>
#include <sstream>
#include <string>
#include <utility>
#include <vector>

namespace {

constexpr size_t kMaxWords = 256;
constexpr uint64_t kCheckpointCycles = 1048576;
constexpr size_t kMaxEventBytes = 16 * 1024 * 1024;
constexpr size_t kBiosSize = 131072;

struct Field {
    std::string name;
    size_t word;
    size_t width;
};

struct Region {
    std::string name;
    std::vector<uint8_t> bytes;
};

struct Write {
    size_t region;
    size_t offset;
    std::vector<uint8_t> bytes;
};

std::string base64(const uint8_t* data, size_t size) {
    static const char table[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string out;
    out.reserve(((size + 2) / 3) * 4);
    for (size_t i = 0; i < size; i += 3) {
        const uint32_t a = data[i];
        const uint32_t b = i + 1 < size ? data[i + 1] : 0;
        const uint32_t c = i + 2 < size ? data[i + 2] : 0;
        const uint32_t bits = (a << 16) | (b << 8) | c;
        out.push_back(table[(bits >> 18) & 63]);
        out.push_back(table[(bits >> 12) & 63]);
        out.push_back(i + 1 < size ? table[(bits >> 6) & 63] : '=');
        out.push_back(i + 2 < size ? table[bits & 63] : '=');
    }
    return out;
}

bool read_bytes(const svOpenArrayHandle array, std::vector<uint8_t>& out) {
    const int count = svSize(array, 1);
    if (count < 0) return false;
    out.resize(static_cast<size_t>(count));
    const int left = svLeft(array, 1);
    const int step = left <= svRight(array, 1) ? 1 : -1;
    for (int i = 0; i < count; ++i) {
        svLogicVecVal value{};
        svGetLogicArrElem1VecVal(&value, array, left + step * i);
        if (value.bval & 0xff) return false;
        out[static_cast<size_t>(i)] = static_cast<uint8_t>(value.aval);
    }
    return true;
}

bool read_words(const svOpenArrayHandle array, std::vector<uint8_t>& out) {
    const int count = svSize(array, 1);
    if (count < 0) return false;
    out.resize(static_cast<size_t>(count) * 4);
    const int left = svLeft(array, 1);
    const int step = left <= svRight(array, 1) ? 1 : -1;
    for (int i = 0; i < count; ++i) {
        svLogicVecVal value{};
        svGetLogicArrElem1VecVal(&value, array, left + step * i);
        if (value.bval) return false;
        for (unsigned byte = 0; byte < 4; ++byte)
            out[static_cast<size_t>(i) * 4 + byte] = static_cast<uint8_t>(value.aval >> (byte * 8));
    }
    return true;
}

class Capture {
public:
    ~Capture() { if (file_) std::fclose(file_); }

    bool open(const char* path, const char* schema, const svLogicVecVal* state,
              const svOpenArrayHandle ram, const svOpenArrayHandle vram,
              const svOpenArrayHandle rom, const svOpenArrayHandle shadow,
              const svLogicVecVal* shadow_valid, bool soc, bool ram_present) {
        if (!path || !schema || !state || !parse_schema(schema)) return fail("invalid state schema");
        if (const char* configured = std::getenv("OPENX86_CAPTURE_CHECKPOINT_CYCLES")) {
            char* end = nullptr;
            const unsigned long long parsed = std::strtoull(configured, &end, 10);
            if (!end || *end != '\0' || parsed == 0) return fail("invalid checkpoint interval");
            checkpoint_cycles_ = parsed;
        }
        soc_ = soc;
        if (soc_) {
            std::vector<uint8_t> ram_bytes, vram_bytes, shadow_bytes;
            if ((ram_present && !read_words(ram, ram_bytes)) || !read_bytes(vram, vram_bytes) ||
                !read_bytes(rom, rom_) || !read_bytes(shadow, shadow_bytes) ||
                rom_.size() != kBiosSize || shadow_bytes.size() != kBiosSize || !shadow_valid)
                return fail("cannot read initial SoC memory");
            std::vector<uint8_t> effective_rom = rom_;
            for (size_t i = 0; i < kBiosSize; ++i) {
                const uint32_t bit = uint32_t{1} << (i & 31);
                if (shadow_valid[i >> 5].bval & bit) return fail("unknown BIOS shadow validity");
                if (shadow_valid[i >> 5].aval & bit) effective_rom[i] = shadow_bytes[i];
            }
            regions_.push_back({"000C0000:BIOS", std::move(effective_rom)});
            regions_.push_back({"000A0000:VRAM", std::move(vram_bytes)});
            aliases_ = {{"000E0000:BIOS", "000C0000:BIOS"},
                        {"FFFE0000:BIOS", "000C0000:BIOS"}};
            if (ram_present) {
                regions_.push_back({"00000000:RAM", std::move(ram_bytes)});
                aliases_.push_back({"01000000:RAM", "00000000:RAM"});
            }
        } else {
            std::vector<uint8_t> vram_bytes;
            if (!read_bytes(vram, vram_bytes)) return fail("cannot read initial VGA memory");
            regions_.push_back({"000A0000:VRAM", std::move(vram_bytes)});
        }
        for (size_t i = 0; i < word_count_; ++i) {
            if (state[i].bval) return fail("unknown initial state");
            words_.push_back(state[i].aval);
        }
        scratch_.resize(word_count_);
        file_ = std::fopen(path, "wb");
        if (!file_) return fail("cannot open cycle recording");
        static const unsigned char magic[] = {'O', 'X', '8', '6', 'C', 'Y', 'C', 1};
        if (std::fwrite(magic, 1, sizeof(magic), file_) != sizeof(magic) || std::fflush(file_) != 0)
            return fail("cannot write cycle header");
        first_cycle_ = last_cycle_ = 0;
        return checkpoint();
    }

    bool write(unsigned kind, uint32_t offset, unsigned size, uint32_t value) {
        if (failed_ || !file_ || size == 0 || size > 4) return fail("invalid memory update");
        size_t index;
        if (soc_) {
            if (kind > 2 || (kind == 0 && regions_.size() < 3)) return fail("invalid memory kind");
            index = kind == 0 ? 2 : (kind == 1 ? 1 : 0);
        } else {
            if (kind != 1) return fail("invalid VGA memory kind");
            index = 0;
        }
        Region& region = regions_[index];
        for (unsigned i = 0; i < size; ++i) {
            const size_t target = kind == 2 ? ((static_cast<size_t>(offset) + i) % kBiosSize)
                                            : static_cast<size_t>(offset) + i;
            if (target >= region.bytes.size()) return fail("memory update outside captured region");
            const uint8_t next = static_cast<uint8_t>(value >> (i * 8));
            if (region.bytes[target] == next) continue;
            region.bytes[target] = next;
            pending_.push_back({index, target, {next}});
        }
        return true;
    }

    bool reset_bios() {
        if (!soc_ || failed_) return fail("invalid BIOS reset");
        Region& region = regions_[0];
        for (size_t i = 0; i < rom_.size(); ++i) {
            if (region.bytes[i] != rom_[i]) {
                region.bytes[i] = rom_[i];
                pending_.push_back({0, i, {rom_[i]}});
            }
        }
        return true;
    }

    bool replace_vram(const svOpenArrayHandle vram) {
        if (failed_ || !file_) return false;
        std::vector<uint8_t> next;
        if (!read_bytes(vram, next)) return fail("cannot read VGA memory");
        const size_t index = soc_ ? 1 : 0;
        Region& region = regions_[index];
        if (region.bytes.size() != next.size()) return fail("VGA memory size changed");
        size_t i = 0;
        while (i < next.size()) {
            if (region.bytes[i] == next[i]) { ++i; continue; }
            const size_t start = i;
            std::vector<uint8_t> changed;
            while (i < next.size() && region.bytes[i] != next[i]) {
                changed.push_back(next[i]);
                region.bytes[i] = next[i];
                ++i;
            }
            pending_.push_back({index, start, std::move(changed)});
        }
        return true;
    }

    bool advance(uint64_t cycle, const svLogicVecVal* state) {
        if (failed_ || !file_ || !state || cycle != last_cycle_ + 1) return fail("nonconsecutive cycle");
        for (size_t i = 0; i < word_count_; ++i) {
            if (state[i].bval) return fail("unknown recorded state");
            scratch_[i] = state[i].aval;
        }
        if (cycle - first_cycle_ >= checkpoint_cycles_ || events_.size() - checkpoint_bytes_ >= kMaxEventBytes) {
            if (!flush(cycle - 1)) return false;
            words_.swap(scratch_);
            first_cycle_ = cycle;
            last_cycle_ = cycle;
            pending_.clear();
            return checkpoint();
        }
        changes_.clear();
        for (const Field& field : fields_) {
            bool different = false;
            for (size_t i = 0; i < field.width; ++i)
                different |= words_[field.word + i] != scratch_[field.word + i];
            if (different) append_field(changes_, field, scratch_);
        }
        if (!changes_.empty() || !pending_.empty()) {
            events_ += ",{\"cycle\":" + std::to_string(cycle) + ",\"fields\":{" + changes_ + "},\"writes\":[";
            bool first = true;
            for (const Write& write : pending_) {
                if (!first) events_ += ',';
                first = false;
                events_ += "[\"" + regions_[write.region].name + "\"," + std::to_string(write.offset) + ",\"";
                events_ += base64(write.bytes.data(), write.bytes.size());
                events_ += "\"]";
            }
            events_ += "]}";
        }
        words_.swap(scratch_);
        pending_.clear();
        last_cycle_ = cycle;
        return true;
    }

    bool close() {
        if (failed_ || !file_) return false;
        if (!pending_.empty()) return fail("uncommitted memory changes");
        if (!flush(last_cycle_)) return false;
        const int result = std::fclose(file_);
        file_ = nullptr;
        return result == 0 || fail("cannot close cycle recording");
    }

private:
    bool parse_schema(const char* schema) {
        std::istringstream input(schema);
        std::string line;
        while (std::getline(input, line)) {
            if (line.empty()) continue;
            const size_t colon = line.rfind(':');
            if (colon == std::string::npos || colon == 0 || colon + 2 != line.size()) return false;
            const std::string name = line.substr(0, colon);
            const char width_char = line[colon + 1];
            if (width_char < '1' || width_char > '3' ||
                !std::all_of(name.begin(), name.end(), [](unsigned char c) {
                    return std::isalnum(c) || c == '.' || c == '_';
                })) return false;
            const size_t width = static_cast<size_t>(width_char - '0');
            if (word_count_ + width > kMaxWords) return false;
            fields_.push_back({name, word_count_, width});
            word_count_ += width;
        }
        return !fields_.empty();
    }

    void append_field(std::string& out, const Field& field, const std::vector<uint32_t>& words) const {
        static const char digits[] = "0123456789abcdef";
        if (!out.empty()) out += ',';
        out += "\"" + field.name + "\":\"";
        for (size_t i = field.width; i > 0; --i) {
            const unsigned count = i == field.width && field.width == 3 ? 4 : 8;
            const uint32_t value = words[field.word + i - 1];
            for (unsigned digit = count; digit > 0; --digit)
                out.push_back(digits[(value >> ((digit - 1) * 4)) & 15]);
        }
        out += '"';
    }

    bool checkpoint() {
        std::string fields;
        for (const Field& field : fields_) append_field(fields, field, words_);
        events_ = "[{\"cycle\":" + std::to_string(first_cycle_) + ",\"fields\":{" + fields + "},\"regions\":{";
        bool first = true;
        for (const Region& region : regions_) {
            if (!first) events_ += ',';
            first = false;
            events_ += "\"" + region.name + "\":\"";
            events_ += base64(region.bytes.data(), region.bytes.size());
            events_ += '"';
        }
        events_ += "},\"aliases\":{";
        first = true;
        for (const auto& alias : aliases_) {
            if (!first) events_ += ',';
            first = false;
            events_ += "\"" + alias.first + "\":\"" + alias.second + "\"";
        }
        events_ += "}}";
        checkpoint_bytes_ = events_.size();
        return true;
    }

    bool flush(uint64_t last) {
        std::string raw = events_ + ']';
        if (raw.size() > UINT32_MAX) return fail("cycle block too large");
        uLongf packed_size = compressBound(static_cast<uLong>(raw.size()));
        std::vector<unsigned char> packed(packed_size);
        if (compress2(packed.data(), &packed_size, reinterpret_cast<const Bytef*>(raw.data()),
                      static_cast<uLong>(raw.size()), Z_DEFAULT_COMPRESSION) != Z_OK || packed_size > UINT32_MAX)
            return fail("cannot compress cycle block");
        unsigned char header[28]{};
        put_le(header, first_cycle_, 8);
        put_le(header + 8, last, 8);
        put_le(header + 16, packed_size, 4);
        put_le(header + 20, raw.size(), 4);
        put_le(header + 24, crc32(0, reinterpret_cast<const Bytef*>(raw.data()), static_cast<uInt>(raw.size())), 4);
        if (std::fwrite(header, 1, sizeof(header), file_) != sizeof(header) ||
            std::fwrite(packed.data(), 1, packed_size, file_) != packed_size || std::fflush(file_) != 0)
            return fail("cannot write cycle block");
        return true;
    }

    static void put_le(unsigned char* out, uint64_t value, size_t size) {
        for (size_t i = 0; i < size; ++i) out[i] = static_cast<unsigned char>(value >> (8 * i));
    }

    bool fail(const char* message) {
        if (!failed_) std::fprintf(stderr, "cycle recording error: %s\n", message);
        failed_ = true;
        return false;
    }

    FILE* file_ = nullptr;
    bool failed_ = false;
    bool soc_ = false;
    size_t word_count_ = 0;
    size_t checkpoint_bytes_ = 0;
    uint64_t first_cycle_ = 0;
    uint64_t last_cycle_ = 0;
    uint64_t checkpoint_cycles_ = kCheckpointCycles;
    std::vector<Field> fields_;
    std::vector<uint32_t> words_;
    std::vector<uint32_t> scratch_;
    std::vector<Region> regions_;
    std::vector<std::pair<std::string, std::string>> aliases_;
    std::vector<uint8_t> rom_;
    std::vector<Write> pending_;
    std::string events_;
    std::string changes_;
};

std::unique_ptr<Capture> capture;

}  // namespace

extern "C" int emu_cycle_begin_soc(const char* path, const char* schema, const svLogicVecVal* state,
                                    const svOpenArrayHandle ram, const svOpenArrayHandle vram,
                                    const svOpenArrayHandle rom, const svOpenArrayHandle shadow,
                                    const svLogicVecVal* shadow_valid, svBit ram_present) {
    if (capture) return 0;
    capture.reset(new Capture());
    return capture->open(path, schema, state, ram, vram, rom, shadow, shadow_valid, true, ram_present != 0) ? 1 : 0;
}

extern "C" int emu_cycle_begin_vga(const char* path, const char* schema, const svLogicVecVal* state,
                                    const svOpenArrayHandle vram) {
    if (capture) return 0;
    capture.reset(new Capture());
    return capture->open(path, schema, state, nullptr, vram, nullptr, nullptr, nullptr, false, false) ? 1 : 0;
}

extern "C" int emu_cycle_write(unsigned kind, unsigned offset, unsigned size, unsigned value) {
    return capture && capture->write(kind, offset, size, value) ? 1 : 0;
}

extern "C" int emu_cycle_reset_bios() {
    return capture && capture->reset_bios() ? 1 : 0;
}

extern "C" int emu_cycle_replace_vram(const svOpenArrayHandle vram) {
    return capture && capture->replace_vram(vram) ? 1 : 0;
}

extern "C" int emu_cycle_advance(unsigned long long cycle, const svLogicVecVal* state) {
    return capture && capture->advance(cycle, state) ? 1 : 0;
}

extern "C" int emu_cycle_end() {
    if (!capture) return 0;
    const bool ok = capture->close();
    capture.reset();
    return ok ? 1 : 0;
}
