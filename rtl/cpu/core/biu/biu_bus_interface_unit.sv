// ============================================================================
//  Copyright (c) 2026 OpenX86
//
//  Licensed under the Apache License, Version 2.0 (the "License");
//  you may not use this file except in compliance with the License.
//  You may obtain a copy of the License at
//
//      http://www.apache.org/licenses/LICENSE-2.0
//
//  Unless required by applicable law or agreed to in writing, software
//  distributed under the License is distributed on an "AS IS" BASIS,
//  WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
//  See the License for the specific language governing permissions and
//  limitations under the License.
//
// ----------------------------------------------------------------------------
//  File       : biu_bus_interface_unit.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-29 04:13:25 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  Select the MMU page-table master or the uncached access master.
// ----------------------------------------------------------------------------
//  Description:
//  The adapter already arbitrates instruction and data requests. The BIU
//  arbitrates only that combined access stream against page-table reads,
//  giving an eligible MMU request priority. A selected request stays latched
//  until the external bus reports completion. Read data and ready are
//  registered for the selected master. A completed master cannot restart
//  while its ready pulse is high, but the other master may use that cycle.
// ============================================================================

module biu_bus_interface_unit (
    // Page-table reads
    input  logic         i_mmu_valid, // Indicates a valid MMU transfer
    output logic         o_mmu_ready, // Indicates readiness for MMU
    input  logic [31: 0] i_mmu_address, // MMU address
    output logic [31: 0] o_mmu_data_read, // MMU read data
    // Uncached instruction/data accesses
    input  logic         i_access_valid, // Indicates a valid access transfer
    output logic         o_access_ready, // Indicates readiness for access
    input  logic         i_access_write, // Access write
    input  logic         i_access_io, // Access I/O
    input  logic [ 1: 0] i_access_size, // Access size
    input  logic [31: 0] i_access_address, // Access address
    input  logic [31: 0] i_access_wdata, // Access write data
    output logic [31: 0] o_access_rdata, // Access read data
    // External bus transaction
    output logic         o_bus_valid, // Indicates a valid bus transfer
    input  logic         i_bus_ready, // Indicates readiness for bus
    output logic         o_bus_write_enable, // Enables bus write
    output logic         o_bus_io_access, // Bus I/O access
    output logic [ 1: 0] o_bus_size, // Bus size
    output logic [31: 0] o_bus_address, // Bus address
    input  logic [31: 0] i_bus_data_read, // Bus read data
    output logic [31: 0] o_bus_data_write, // Bus write data
    input  logic         clk, // Module clock
    input  logic         rst_n // Active-low reset
);

    typedef enum logic [1: 0] {
        BIU_IDLE,
        BIU_MMU,
        BIU_ACCESS
    } biu_state_t;
    biu_state_t biu_state;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            biu_state          <= BIU_IDLE;
            o_bus_valid        <= 1'b0;
            o_bus_write_enable <= 1'b0;
            o_bus_io_access    <= 1'b0;
            o_bus_size         <= 2'b10;
            o_bus_address      <= 32'h0;
            o_bus_data_write   <= 32'h0;
            o_mmu_ready        <= 1'b0;
            o_access_ready     <= 1'b0;
            o_mmu_data_read    <= 32'h0;
            o_access_rdata     <= 32'h0;
        end else begin
            o_mmu_ready    <= 1'b0;
            o_access_ready <= 1'b0;
            case (biu_state)
                BIU_IDLE: begin
                    if (i_mmu_valid && !o_mmu_ready) begin
                        biu_state          <= BIU_MMU;
                        o_bus_valid        <= 1'b1;
                        o_bus_write_enable <= 1'b0;
                        o_bus_io_access    <= 1'b0;
                        o_bus_size         <= 2'b10;
                        o_bus_address      <= i_mmu_address;
                        o_bus_data_write   <= 32'h0;
                    end else if (i_access_valid && !o_access_ready) begin
                        biu_state          <= BIU_ACCESS;
                        o_bus_valid        <= 1'b1;
                        o_bus_write_enable <= i_access_write;
                        o_bus_io_access    <= i_access_io;
                        o_bus_size         <= i_access_size;
                        o_bus_address      <= i_access_address;
                        o_bus_data_write   <= i_access_wdata;
                    end
                end
                BIU_MMU: begin
                    if (i_bus_ready) begin
                        o_mmu_data_read <= i_bus_data_read;
                        o_mmu_ready     <= 1'b1;
                        o_bus_valid     <= 1'b0;
                        biu_state       <= BIU_IDLE;
                    end
                end
                BIU_ACCESS: begin
                    if (i_bus_ready) begin
                        o_access_rdata <= i_bus_data_read;
                        o_access_ready <= 1'b1;
                        o_bus_valid    <= 1'b0;
                        biu_state      <= BIU_IDLE;
                    end
                end
                default: begin
                    biu_state   <= BIU_IDLE;
                    o_bus_valid <= 1'b0;
                end
            endcase
        end
    end

`ifndef SYNTHESIS
    assert property (@(posedge clk) disable iff (!rst_n)
        !(o_mmu_ready && o_access_ready));
    assert property (@(posedge clk) disable iff (!rst_n)
        o_bus_valid && !i_bus_ready |=> o_bus_valid &&
        $stable({o_bus_address, o_bus_write_enable, o_bus_io_access, o_bus_size, o_bus_data_write}));
`endif
endmodule
