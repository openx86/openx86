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
// ----------------------------------------------------------------------------
//  File        : emu_soc_capture_schema.svh
//  Author      : Chang Wei <changwei1006@gmail.com>
//  Description : Snapshot field layout for cycle-accurate SoC recording
// ============================================================================

    localparam string LP_CYCLE_SCHEMA = {
        "cpu.eax:1\n",
        "cpu.ebx:1\n",
        "cpu.ecx:1\n",
        "cpu.edx:1\n",
        "cpu.esp:1\n",
        "cpu.ebp:1\n",
        "cpu.esi:1\n",
        "cpu.edi:1\n",
        "cpu.eip:1\n",
        "cpu.eflags:1\n",
        "cpu.a20:1\n",
        "cpu.gdtr.base:1\n",
        "cpu.gdtr.limit:1\n",
        "cpu.idtr.base:1\n",
        "cpu.idtr.limit:1\n",
        "cpu.cr0:1\n",
        "cpu.cr1:1\n",
        "cpu.cr2:1\n",
        "cpu.cr3:1\n",
        "cpu.cr4:1\n",
        "cpu.cr5:1\n",
        "cpu.cr6:1\n",
        "cpu.cr7:1\n",
        "cpu.dr0:1\n",
        "cpu.dr1:1\n",
        "cpu.dr2:1\n",
        "cpu.dr3:1\n",
        "cpu.dr4:1\n",
        "cpu.dr5:1\n",
        "cpu.dr6:1\n",
        "cpu.dr7:1\n",
        "cpu.tr0:1\n",
        "cpu.tr1:1\n",
        "cpu.tr2:1\n",
        "cpu.tr3:1\n",
        "cpu.tr4:1\n",
        "cpu.tr5:1\n",
        "cpu.tr6:1\n",
        "cpu.tr7:1\n",
        "cpu.cs.selector:1\n",
        "cpu.cs.descriptor:2\n",
        "cpu.ds.selector:1\n",
        "cpu.ds.descriptor:2\n",
        "cpu.es.selector:1\n",
        "cpu.es.descriptor:2\n",
        "cpu.fs.selector:1\n",
        "cpu.fs.descriptor:2\n",
        "cpu.gs.selector:1\n",
        "cpu.gs.descriptor:2\n",
        "cpu.ss.selector:1\n",
        "cpu.ss.descriptor:2\n",
        "cpu.st0:3\n",
        "cpu.st1:3\n",
        "cpu.st2:3\n",
        "cpu.st3:3\n",
        "cpu.st4:3\n",
        "cpu.st5:3\n",
        "cpu.st6:3\n",
        "cpu.st7:3\n",
        "cpu.fcw:1\n",
        "cpu.fsw:1\n",
        "soc.bus_valid:1\n",
        "soc.bus_ready:1\n",
        "soc.bus_busy:1\n",
        "soc.bus_we:1\n",
        "soc.bus_io:1\n",
        "soc.bus_addr:1\n",
        "soc.bus_rdata:1\n",
        "soc.bus_wdata:1\n",
        "soc.bus_be_n:1\n",
        "soc.pic_intr:1\n",
        "soc.pic_inta:1\n",
        "soc.pic_inta_vector:1\n",
        "soc.vga_mem_en_w:1\n",
        "soc.vga_mem_en_r:1\n",
        "soc.vga_mem_addr:1\n",
        "soc.vga_mem_data_w:1\n",
        "soc.vga_mem_data_r:1\n",
        "soc.o_sdram_en:1\n",
        "soc.o_sdram_we:1\n",
        "soc.o_sdram_addr_off:1\n",
        "soc.i_sdram_ready:1\n",
        "soc.i_sdram_busy:1\n",
        "pic.m.imr:1\n",
        "pic.m.irr:1\n",
        "pic.m.isr:1\n",
        "pic.m.icw2_vec:1\n",
        "pic.s.imr:1\n",
        "pic.s.irr:1\n",
        "pic.s.isr:1\n",
        "pic.s.icw2_vec:1\n",
        "pit.0.count:1\n",
        "pit.0.reload:1\n",
        "pit.0.mode:1\n",
        "pit.0.out_r:1\n",
        "pit.1.count:1\n",
        "pit.1.reload:1\n",
        "pit.1.mode:1\n",
        "pit.1.out_r:1\n",
        "pit.2.count:1\n",
        "pit.2.reload:1\n",
        "pit.2.mode:1\n",
        "pit.2.out_r:1\n",
        "dma.command:1\n",
        "dma.request:1\n",
        "dma.mask:1\n",
        "dma.status_tc:1\n",
        "com1.ier:1\n",
        "com1.lcr:1\n",
        "com1.mcr:1\n",
        "com1.lsr:1\n",
        "com1.msr:1\n",
        "com2.ier:1\n",
        "com2.lcr:1\n",
        "com2.mcr:1\n",
        "com2.lsr:1\n",
        "com2.msr:1\n",
        "com3.ier:1\n",
        "com3.lcr:1\n",
        "com3.mcr:1\n",
        "com3.lsr:1\n",
        "com3.msr:1\n",
        "com4.ier:1\n",
        "com4.lcr:1\n",
        "com4.mcr:1\n",
        "com4.lsr:1\n",
        "com4.msr:1\n",
        "dma.0.current_addr:1\n",
        "dma.0.current_count:1\n",
        "dma.0.base_addr:1\n",
        "dma.0.base_count:1\n",
        "dma.0.mode:1\n",
        "dma.1.current_addr:1\n",
        "dma.1.current_count:1\n",
        "dma.1.base_addr:1\n",
        "dma.1.base_count:1\n",
        "dma.1.mode:1\n",
        "dma.2.current_addr:1\n",
        "dma.2.current_count:1\n",
        "dma.2.base_addr:1\n",
        "dma.2.base_count:1\n",
        "dma.2.mode:1\n",
        "dma.3.current_addr:1\n",
        "dma.3.current_count:1\n",
        "dma.3.base_addr:1\n",
        "dma.3.base_count:1\n",
        "dma.3.mode:1\n",
        "rtc.index_reg:1\n",
        "rtc.sec_bin:1\n",
        "rtc.min_bin:1\n",
        "rtc.hour_bin:1\n",
        "rtc.dom_bin:1\n",
        "rtc.month_bin:1\n",
        "rtc.year_bin:1\n",
        "rtc.pie_en:1\n",
        "rtc.aie_en:1\n",
        "rtc.uie_en:1\n",
        "rtc.reg_c_irqf:1\n",
        "ps2.command_byte:1\n",
        "ps2.status_rd:1\n",
        "ps2.kbd_count:1\n",
        "ps2.aux_count:1\n",
        "ps2.kbd_irq_en:1\n",
        "ps2.aux_irq_en:1\n",
        "reserved.capture_0:1\n",
        "reserved.capture_1:1\n",
        "reserved.capture_2:1\n",
        "reserved.capture_3:1\n",
        "reserved.capture_4:1\n",
        "reserved.capture_5:1\n",
        "reserved.capture_6:1\n",
        "lpt1.data_reg:1\n",
        "lpt1.ctrl_reg:1\n",
        "lpt2.data_reg:1\n",
        "lpt2.ctrl_reg:1\n",
        "ide.sector_cnt:1\n",
        "ide.lba_lo:1\n",
        "ide.lba_mid:1\n",
        "ide.lba_hi:1\n",
        "ide.drv_head:1\n",
        "ide.status_r:1\n",
        "ide.error_r:1\n",
        "ide.identify_active:1\n",
        "ide.buf_ptr:1\n",
        "ide.sectors_left:1\n",
        "sysport.port_b_latch:1\n",
        "sysport.port_a92_latch:1\n",
        "vga.misc_out_reg:1\n",
        "vga.vga_mode:1\n",
        "vga.h_count:1\n",
        "vga.v_count:1\n",
        "vga.video_active:1\n",
        "pci.cfg_addr:1\n",
        "pci.pam0:1\n",
        "pci.pam1:1\n",
        "pci.pam2:1\n",
        "pci.pam3:1\n",
        "pci.pam4:1\n",
        "pci.pam5:1\n",
        "pci.pam6:1\n",
        "cpu.reset_n:1\n"
    };
    logic [8191: 0] cycle_capture_state;

    always_comb begin
        cycle_capture_state = '0;
        cycle_capture_state[0 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_EAX);
        cycle_capture_state[32 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_EBX);
        cycle_capture_state[64 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_ECX);
        cycle_capture_state[96 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_EDX);
        cycle_capture_state[128 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_ESP);
        cycle_capture_state[160 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_EBP);
        cycle_capture_state[192 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_ESI);
        cycle_capture_state[224 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.o_EDI);
        cycle_capture_state[256 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.EIP);
        cycle_capture_state[288 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.EFLAGS);
        cycle_capture_state[320 +: 32] = 32'(u_soc.u_bus_controller.sysport_a20_en);
        cycle_capture_state[352 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.GDTR_base);
        cycle_capture_state[384 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.GDTR_limit);
        cycle_capture_state[416 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.IDTR_base);
        cycle_capture_state[448 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.IDTR_limit);
        cycle_capture_state[480 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr0_data);
        cycle_capture_state[512 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr1_data);
        cycle_capture_state[544 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr2_data);
        cycle_capture_state[576 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr3_data);
        cycle_capture_state[608 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr4_data);
        cycle_capture_state[640 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr5_data);
        cycle_capture_state[672 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr6_data);
        cycle_capture_state[704 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.cr7_data);
        cycle_capture_state[736 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr0_data);
        cycle_capture_state[768 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr1_data);
        cycle_capture_state[800 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr2_data);
        cycle_capture_state[832 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr3_data);
        cycle_capture_state[864 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr4_data);
        cycle_capture_state[896 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr5_data);
        cycle_capture_state[928 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr6_data);
        cycle_capture_state[960 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.dr7_data);
        cycle_capture_state[992 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr0_data);
        cycle_capture_state[1024 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr1_data);
        cycle_capture_state[1056 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr2_data);
        cycle_capture_state[1088 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr3_data);
        cycle_capture_state[1120 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr4_data);
        cycle_capture_state[1152 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr5_data);
        cycle_capture_state[1184 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr6_data);
        cycle_capture_state[1216 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.tr7_data);
        cycle_capture_state[1248 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_cs_selector);
        cycle_capture_state[1280 +: 64] = u_soc.u_cpu.cpu_core_0.seg_cs_descriptor;
        cycle_capture_state[1344 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_ds_selector);
        cycle_capture_state[1376 +: 64] = u_soc.u_cpu.cpu_core_0.seg_ds_descriptor;
        cycle_capture_state[1440 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_es_selector);
        cycle_capture_state[1472 +: 64] = u_soc.u_cpu.cpu_core_0.seg_es_descriptor;
        cycle_capture_state[1536 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_fs_selector);
        cycle_capture_state[1568 +: 64] = u_soc.u_cpu.cpu_core_0.seg_fs_descriptor;
        cycle_capture_state[1632 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_gs_selector);
        cycle_capture_state[1664 +: 64] = u_soc.u_cpu.cpu_core_0.seg_gs_descriptor;
        cycle_capture_state[1728 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.seg_ss_selector);
        cycle_capture_state[1760 +: 64] = u_soc.u_cpu.cpu_core_0.seg_ss_descriptor;
        cycle_capture_state[1824 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st0;
        cycle_capture_state[1920 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st1;
        cycle_capture_state[2016 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st2;
        cycle_capture_state[2112 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st3;
        cycle_capture_state[2208 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st4;
        cycle_capture_state[2304 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st5;
        cycle_capture_state[2400 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st6;
        cycle_capture_state[2496 +: 80] = u_soc.u_cpu.cpu_core_0.fpu_st7;
        cycle_capture_state[2592 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.fpu_fcw);
        cycle_capture_state[2624 +: 32] = 32'(u_soc.u_cpu.cpu_core_0.fpu_fsw);
        cycle_capture_state[2656 +: 32] = 32'(u_soc.bus_valid);
        cycle_capture_state[2688 +: 32] = 32'(u_soc.bus_ready);
        cycle_capture_state[2720 +: 32] = 32'(u_soc.bus_busy);
        cycle_capture_state[2752 +: 32] = 32'(u_soc.bus_we);
        cycle_capture_state[2784 +: 32] = 32'(u_soc.bus_io);
        cycle_capture_state[2816 +: 32] = 32'(u_soc.bus_addr);
        cycle_capture_state[2848 +: 32] = 32'(u_soc.bus_rdata);
        cycle_capture_state[2880 +: 32] = 32'(u_soc.bus_wdata);
        cycle_capture_state[2912 +: 32] = 32'(u_soc.bus_be_n);
        cycle_capture_state[2944 +: 32] = 32'(u_soc.pic_intr);
        cycle_capture_state[2976 +: 32] = 32'(u_soc.pic_inta);
        cycle_capture_state[3008 +: 32] = 32'(u_soc.pic_inta_vector);
        cycle_capture_state[3040 +: 32] = 32'(u_soc.vga_mem_en_w);
        cycle_capture_state[3072 +: 32] = 32'(u_soc.vga_mem_en_r);
        cycle_capture_state[3104 +: 32] = 32'(u_soc.vga_mem_addr);
        cycle_capture_state[3136 +: 32] = 32'(u_soc.vga_mem_data_w);
        cycle_capture_state[3168 +: 32] = 32'(u_soc.vga_mem_data_r);
        cycle_capture_state[3200 +: 32] = 32'(u_soc.o_sdram_en);
        cycle_capture_state[3232 +: 32] = 32'(u_soc.o_sdram_we);
        cycle_capture_state[3264 +: 32] = 32'(u_soc.o_sdram_addr_off);
        cycle_capture_state[3296 +: 32] = 32'(u_soc.i_sdram_ready);
        cycle_capture_state[3328 +: 32] = 32'(u_soc.i_sdram_busy);
        cycle_capture_state[3360 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_m.imr);
        cycle_capture_state[3392 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_m.irr);
        cycle_capture_state[3424 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_m.isr);
        cycle_capture_state[3456 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_m.icw2_vec);
        cycle_capture_state[3488 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_s.imr);
        cycle_capture_state[3520 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_s.irr);
        cycle_capture_state[3552 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_s.isr);
        cycle_capture_state[3584 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pic_s.icw2_vec);
        cycle_capture_state[3616 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.count[0]);
        cycle_capture_state[3648 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.reload[0]);
        cycle_capture_state[3680 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.mode[0]);
        cycle_capture_state[3712 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.out_r[0]);
        cycle_capture_state[3744 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.count[1]);
        cycle_capture_state[3776 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.reload[1]);
        cycle_capture_state[3808 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.mode[1]);
        cycle_capture_state[3840 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.out_r[1]);
        cycle_capture_state[3872 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.count[2]);
        cycle_capture_state[3904 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.reload[2]);
        cycle_capture_state[3936 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.mode[2]);
        cycle_capture_state[3968 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pit.out_r[2]);
        cycle_capture_state[4000 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.command);
        cycle_capture_state[4032 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.request);
        cycle_capture_state[4064 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.mask);
        cycle_capture_state[4096 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.status_tc);
        cycle_capture_state[4128 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com1.ier);
        cycle_capture_state[4160 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com1.lcr);
        cycle_capture_state[4192 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com1.mcr);
        cycle_capture_state[4224 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com1.lsr);
        cycle_capture_state[4256 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com1.msr);
        cycle_capture_state[4288 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com2.ier);
        cycle_capture_state[4320 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com2.lcr);
        cycle_capture_state[4352 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com2.mcr);
        cycle_capture_state[4384 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com2.lsr);
        cycle_capture_state[4416 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com2.msr);
        cycle_capture_state[4448 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com3.ier);
        cycle_capture_state[4480 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com3.lcr);
        cycle_capture_state[4512 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com3.mcr);
        cycle_capture_state[4544 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com3.lsr);
        cycle_capture_state[4576 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com3.msr);
        cycle_capture_state[4608 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com4.ier);
        cycle_capture_state[4640 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com4.lcr);
        cycle_capture_state[4672 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com4.mcr);
        cycle_capture_state[4704 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com4.lsr);
        cycle_capture_state[4736 +: 32] = 32'(u_soc.u_bus_controller.u_chip_com4.msr);
        cycle_capture_state[4768 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_addr[0]);
        cycle_capture_state[4800 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_count[0]);
        cycle_capture_state[4832 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_addr[0]);
        cycle_capture_state[4864 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_count[0]);
        cycle_capture_state[4896 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.mode[0]);
        cycle_capture_state[4928 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_addr[1]);
        cycle_capture_state[4960 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_count[1]);
        cycle_capture_state[4992 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_addr[1]);
        cycle_capture_state[5024 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_count[1]);
        cycle_capture_state[5056 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.mode[1]);
        cycle_capture_state[5088 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_addr[2]);
        cycle_capture_state[5120 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_count[2]);
        cycle_capture_state[5152 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_addr[2]);
        cycle_capture_state[5184 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_count[2]);
        cycle_capture_state[5216 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.mode[2]);
        cycle_capture_state[5248 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_addr[3]);
        cycle_capture_state[5280 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.current_count[3]);
        cycle_capture_state[5312 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_addr[3]);
        cycle_capture_state[5344 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.base_count[3]);
        cycle_capture_state[5376 +: 32] = 32'(u_soc.u_bus_controller.u_chip_dma.mode[3]);
        cycle_capture_state[5408 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.index_reg);
        cycle_capture_state[5440 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.sec_bin);
        cycle_capture_state[5472 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.min_bin);
        cycle_capture_state[5504 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.hour_bin);
        cycle_capture_state[5536 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.dom_bin);
        cycle_capture_state[5568 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.month_bin);
        cycle_capture_state[5600 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.year_bin);
        cycle_capture_state[5632 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.pie_en);
        cycle_capture_state[5664 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.aie_en);
        cycle_capture_state[5696 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.uie_en);
        cycle_capture_state[5728 +: 32] = 32'(u_soc.u_bus_controller.u_chip_rtc.reg_c_irqf);
        cycle_capture_state[5760 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.command_byte);
        cycle_capture_state[5792 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.status_rd);
        cycle_capture_state[5824 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.kbd_count);
        cycle_capture_state[5856 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.aux_count);
        cycle_capture_state[5888 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.kbd_irq_en);
        cycle_capture_state[5920 +: 32] = 32'(u_soc.u_bus_controller.u_chip_ps2.aux_irq_en);
        cycle_capture_state[6176 +: 32] = 32'(u_soc.u_bus_controller.u_chip_lpt1.data_reg);
        cycle_capture_state[6208 +: 32] = 32'(u_soc.u_bus_controller.u_chip_lpt1.ctrl_reg);
        cycle_capture_state[6240 +: 32] = 32'(u_soc.u_bus_controller.u_chip_lpt2.data_reg);
        cycle_capture_state[6272 +: 32] = 32'(u_soc.u_bus_controller.u_chip_lpt2.ctrl_reg);
        cycle_capture_state[6304 +: 32] = 32'(u_soc.u_bus_controller.u_ide.sector_cnt);
        cycle_capture_state[6336 +: 32] = 32'(u_soc.u_bus_controller.u_ide.lba_lo);
        cycle_capture_state[6368 +: 32] = 32'(u_soc.u_bus_controller.u_ide.lba_mid);
        cycle_capture_state[6400 +: 32] = 32'(u_soc.u_bus_controller.u_ide.lba_hi);
        cycle_capture_state[6432 +: 32] = 32'(u_soc.u_bus_controller.u_ide.drv_head);
        cycle_capture_state[6464 +: 32] = 32'(u_soc.u_bus_controller.u_ide.status_r);
        cycle_capture_state[6496 +: 32] = 32'(u_soc.u_bus_controller.u_ide.error_r);
        cycle_capture_state[6528 +: 32] = 32'(u_soc.u_bus_controller.u_ide.identify_active);
        cycle_capture_state[6560 +: 32] = 32'(u_soc.u_bus_controller.u_ide.buf_ptr);
        cycle_capture_state[6592 +: 32] = 32'(u_soc.u_bus_controller.u_ide.sectors_left);
        cycle_capture_state[6624 +: 32] = 32'(u_soc.u_bus_controller.u_chip_sysport.port_b_latch);
        cycle_capture_state[6656 +: 32] = 32'(u_soc.u_bus_controller.u_chip_sysport.port_a92_latch);
        cycle_capture_state[6688 +: 32] = 32'(u_soc.u_vga.misc_out_reg);
        cycle_capture_state[6720 +: 32] = 32'(u_soc.u_vga.vga_mode);
        cycle_capture_state[6752 +: 32] = 32'(u_soc.u_vga.h_count);
        cycle_capture_state[6784 +: 32] = 32'(u_soc.u_vga.v_count);
        cycle_capture_state[6816 +: 32] = 32'(u_soc.u_vga.video_active);
        cycle_capture_state[6848 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.cfg_addr);
        cycle_capture_state[6880 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[0]);
        cycle_capture_state[6912 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[1]);
        cycle_capture_state[6944 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[2]);
        cycle_capture_state[6976 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[3]);
        cycle_capture_state[7008 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[4]);
        cycle_capture_state[7040 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[5]);
        cycle_capture_state[7072 +: 32] = 32'(u_soc.u_bus_controller.u_chip_pci.pam[6]);
        cycle_capture_state[7104 +: 32] = 32'(rst_n);
    end
