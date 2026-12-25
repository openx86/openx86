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
//  File        : tb_chipset_uvm_top.sv
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Combined top for selecting a chipset UVM environment
// ----------------------------------------------------------------------------
//  Module Overview:
//  UVM verification component: combined top instantiating every
//  per-controller chipset UVM testbench top for a shared build.
// ============================================================================


module tb_chipset_uvm_top;
    tb_bios_top u_bios ();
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
