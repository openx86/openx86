// ============================================================================
//  Copyright (c) 2026 Chang Wei
//
//  Permission is hereby granted, free of charge, to any person obtaining a copy
//  of this software and associated documentation files (the "Software"), to deal
//  in the Software without restriction, including without limitation the rights
//  to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
//  copies of the Software, subject to the following conditions:
//
//  The above copyright notice and this permission notice shall be included in
//  all copies or substantial portions of the Software.
//
//  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
//
// ----------------------------------------------------------------------------
//  File        : isa_test_harness.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Shared CPU and memory environment for ISA testbenches
// ============================================================================

    logic         clk;
    logic         rst_n;
    logic         mmu_valid;
    logic [31: 0] mmu_address;
    logic         code_valid;
    logic [31: 0] code_address;
    logic [31: 0] code_data_read;
    logic         data_valid;
    logic         data_write_enable;
    logic         data_io_access;
    logic [ 1: 0] data_size;
    logic [31: 0] data_address;
    logic [31: 0] data_data_read;
    logic [31: 0] data_data_write;
    logic         ferr_n;
    logic [ 7: 0] code_mem [0: 4095];
    logic [31: 0] data_mem [0: 1023];
    integer       code_pos;
    integer       execution_mode;
    logic         case_completed;
    logic [31: 0] io_latch;
    logic [31: 0] io_port;
    logic         irq_pending;
    logic         irq_sent;
    logic         irq_ack;
    logic [63: 0] data_window;

    always #1 clk = ~clk;

    // The reset vector and the program use the low 12 address bits.
    assign code_data_read = {code_mem[{code_address[11: 2], 2'b11}],
                             code_mem[{code_address[11: 2], 2'b10}],
                             code_mem[{code_address[11: 2], 2'b01}],
                             code_mem[{code_address[11: 2], 2'b00}]};
    assign data_window = {data_mem[10'(data_address[11: 2] + 10'd1)], data_mem[data_address[11: 2]]};
    assign data_data_read = data_io_access ?
                            ((data_address == io_port) ? io_latch : 32'h0000_0000) :
                            ((data_size == 2'b10 || (data_size == 2'b01 && data_address[1: 0] == 2'b11)) ?
                             32'(data_window >> (data_address[1: 0] * 8)) : data_mem[data_address[11: 2]]);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            io_latch <= 32'h0000_0000;
            io_port  <= 32'hffff_ffff;
        end else if (data_valid && data_write_enable && data_io_access) begin
            io_latch <= data_data_write;
            io_port  <= data_address;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            irq_pending <= 1'b0;
            irq_sent    <= 1'b0;
        end else if (irq_ack) begin
            irq_pending <= 1'b0;
        end else if (execution_mode == 3 && !irq_sent && dut.u_pipeline.pipe_hlt) begin
            irq_pending <= 1'b1;
            irq_sent    <= 1'b1;
        end
    end

    always_ff @(posedge clk) begin
        if (rst_n && data_valid && data_write_enable && !data_io_access) begin
            case (data_size)
                2'b00: begin
                    case (data_address[1: 0])
                        2'b00: data_mem[data_address[11: 2]][ 7: 0] <= data_data_write[7: 0];
                        2'b01: data_mem[data_address[11: 2]][15: 8] <= data_data_write[7: 0];
                        2'b10: data_mem[data_address[11: 2]][23:16] <= data_data_write[7: 0];
                        2'b11: data_mem[data_address[11: 2]][31:24] <= data_data_write[7: 0];
                    endcase
                end
                2'b01: begin
                    if (data_address[1: 0] == 2'b11) begin
                        data_mem[data_address[11: 2]][31: 24] <= data_data_write[7: 0];
                        data_mem[10'(data_address[11: 2] + 10'd1)][7: 0] <= data_data_write[15: 8];
                    end else if (data_address[1] == 1'b0)
                        data_mem[data_address[11: 2]][15: 0] <= data_data_write[15: 0];
                    else
                        data_mem[data_address[11: 2]][31:16] <= data_data_write[15: 0];
                end
                default: begin
                    case (data_address[1: 0])
                        2'b00: data_mem[data_address[11: 2]] <= data_data_write;
                        2'b01: begin
                            data_mem[data_address[11: 2]][31: 8] <= data_data_write[23: 0];
                            data_mem[10'(data_address[11: 2] + 10'd1)][7: 0] <= data_data_write[31: 24];
                        end
                        2'b10: begin
                            data_mem[data_address[11: 2]][31: 16] <= data_data_write[15: 0];
                            data_mem[10'(data_address[11: 2] + 10'd1)][15: 0] <= data_data_write[31: 16];
                        end
                        2'b11: begin
                            data_mem[data_address[11: 2]][31: 24] <= data_data_write[7: 0];
                            data_mem[10'(data_address[11: 2] + 10'd1)][23: 0] <= data_data_write[31: 8];
                        end
                    endcase
                end
            endcase
        end
    end

    cpu_core dut (
        .o_mmu_valid         (mmu_valid),
        .i_mmu_ready         (1'b1),
        .o_mmu_address       (mmu_address),
        .i_mmu_data_read     (32'h0000_0000),
        .o_code_valid        (code_valid),
        .i_code_ready        (code_valid),
        .o_code_address      (code_address),
        .i_code_data_read    (code_data_read),
        .o_data_valid        (data_valid),
        .i_data_ready        (data_valid),
        .o_data_write_enable (data_write_enable),
        .o_data_io_access    (data_io_access),
        .o_data_size         (data_size),
        .o_data_address      (data_address),
        .i_data_data_read    (data_data_read),
        .o_data_data_write   (data_data_write),
        .i_intr              (irq_pending),
        .i_nmi               (1'b0),
        .i_inta_vector       (8'h20),
        .o_inta              (irq_ack),
        .o_ferr_n            (ferr_n),
        .clk                 (clk),
        .rst_n               (rst_n)
    );

    task automatic prepare_case(input int mode = 0, input bit enable_sse = 1'b0);
        rst_n = 1'b0;
        execution_mode = mode;
        for (int i = 0; i < 4096; i++)
            code_mem[i] = 8'h90;
        for (int i = 0; i < 1024; i++)
            data_mem[i] = 32'h0000_0000;
        // Jump from the reset vector to offset zero.
        code_mem[12'hff0] = 8'he9;
        code_mem[12'hff1] = 8'h0d;
        code_mem[12'hff2] = 8'h00;
        code_pos = 0;
        if (enable_sse) begin
            // Enable OSFXSR in real mode before entering either protected mode.
            load_program(2048'h5866_e022_0f00_0002_00b8_6650_66, 13);
        end
        if (mode == 1 || mode == 2) begin
            // Flat code and data descriptors, plus the GDTR operand.
            data_mem[10'h0c2] = 32'h0000_ffff;
            data_mem[10'h0c3] = (mode == 1) ? 32'h0000_9a00 : 32'h00cf_9a00;
            data_mem[10'h0c4] = 32'h0000_ffff;
            data_mem[10'h0c5] = (mode == 1) ? 32'h0000_9200 : 32'h00cf_9200;
            data_mem[10'h0c6] = 32'h0300_0017;
            // LGDT, set CR0.PE, then far jump to selector 8, offset 0x100.
            load_program(2048'h0008_0100_eac0_220f_01c8_8366_c020_0f03_1816_010f, 20);
            code_pos = 256;
            if (mode == 1)
                load_program(2048'h0000_0000_b866_e88e_e08e_d08e_c08e_d88e_0010_b8, 19);
            else
                load_program(2048'h0000_0000_b8e8_8ee0_8ed0_8ec0_8ed8_8e00_10b8_66, 19);
        end
    endtask

    task automatic emit_byte(input logic [7: 0] value);
        if (code_pos >= 12'hff0)
            $fatal(1, "Program exceeds code memory");
        code_mem[code_pos] = value;
        code_pos++;
    endtask

    task automatic load_program(input logic [2047: 0] program_data, input int length);
        if (length > 256)
            $fatal(1, "Program exceeds packed input");
        for (int i = 0; i < length; i++)
            emit_byte(program_data[i * 8 +: 8]);
    endtask

    task automatic run_case(input string case_name, input bit strict_timeout = 1'b1,
                            input bit end_code_32 = 1'b0);
        int cycles;
        // MOV byte [0x0f00], 0xa5 preserves the tested registers and flags.
        emit_byte(8'hc6);
        emit_byte((execution_mode == 2 || end_code_32) ? 8'h05 : 8'h06);
        emit_byte(8'h00);
        emit_byte(8'h0f);
        if (execution_mode == 2 || end_code_32) begin
            emit_byte(8'h00);
            emit_byte(8'h00);
        end
        emit_byte(8'ha5);
        emit_byte(8'heb);
        emit_byte(8'hfe);
        repeat (4) @(negedge clk);
        rst_n = 1'b1;
        cycles = 0;
        while (data_mem[10'h3c0][7: 0] != 8'ha5 && cycles < 5000) begin
            @(negedge clk);
            cycles++;
        end
        case_completed = (cycles != 5000);
        if (!case_completed && strict_timeout)
            $fatal(1, "FAIL %s timed out", case_name);
    endtask

    task automatic check_value(input string name, input logic [31: 0] got, expected);
        if (got !== expected)
            $fatal(1, "FAIL %s got=%08h expected=%08h", name, got, expected);
    endtask

    task automatic check_vector_value(input string name, input logic [2721: 0] vector_data,
                                      input int slot, input logic [31: 0] got);
        logic [31: 0] mask;
        logic [31: 0] expected;
        mask = vector_data[2112 + slot * 64 +: 32];
        expected = vector_data[2080 + slot * 64 +: 32];
        if (mask != 32'h0000_0000)
            check_value(name, got & mask, expected);
    endtask

    task automatic run_vector(input logic [2721: 0] vector_data, input string name);
        prepare_case(int'(vector_data[2721: 2720]), vector_data[17]);
        load_program(vector_data[2079: 32], int'(vector_data[15: 0]));
        run_case(name, 1'b1, vector_data[16]);
        check_vector_value({name, "_eax"}, vector_data, 0, dut.u_rf_gpr_eax.register);
        check_vector_value({name, "_ebx"}, vector_data, 1, dut.u_rf_gpr_ebx.register);
        check_vector_value({name, "_ecx"}, vector_data, 2, dut.u_rf_gpr_ecx.register);
        check_vector_value({name, "_edx"}, vector_data, 3, dut.u_rf_gpr_edx.register);
        check_vector_value({name, "_esp"}, vector_data, 4, dut.u_rf_gpr_esp.register);
        check_vector_value({name, "_ebp"}, vector_data, 5, dut.u_rf_gpr_ebp.register);
        check_vector_value({name, "_esi"}, vector_data, 6, dut.u_rf_gpr_esi.register);
        check_vector_value({name, "_edi"}, vector_data, 7, dut.u_rf_gpr_edi.register);
        check_vector_value({name, "_flags"}, vector_data, 8, dut.u_rf_eflags.flags_reg);
        check_vector_value({name, "_memory"}, vector_data, 9, data_mem[128]);
    endtask
