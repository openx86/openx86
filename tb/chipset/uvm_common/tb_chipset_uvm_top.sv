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
//  File       : tb_chipset_uvm_top.sv
//  Author     : Chang Wei <changwei1006@gmail.com>
//  Updated at : 2026-12-27 19:41:23 (UTC+0)
// ----------------------------------------------------------------------------
//  Overview:
//  UVM verification component: combined top instantiating every
//  per-controller chipset UVM testbench top for a shared build.
// ----------------------------------------------------------------------------
//  Description:
//  Combined top for selecting a chipset UVM environment
// ============================================================================

module tb_chipset_uvm_top;
    tb_dma_top  u_dma  ();
    tb_fdc_top  u_fdc  ();
    tb_lpt_top  u_lpt  ();
    tb_pic_top  u_pic  ();
    tb_pci_top  u_pci  ();
    tb_pit_top  u_pit  ();
    tb_ps2_top  u_ps2  ();
    tb_rtc_top  u_rtc  ();
    tb_sysport_top u_sysport ();
    tb_uart_top u_uart ();
endmodule
