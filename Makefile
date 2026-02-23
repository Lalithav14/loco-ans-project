SRCS = tans_tables.v \
       loco_predictor.v \
       tans_encoder.v \
       tans_decoder.v \
       bit_packer.v \
       loco_ans_encoder_top.v \
       loco_ans_decoder_top.v

TB   = tb_loco_ans.v
TOP  = tb_loco_ans
OUT  = sim_loco_ans

sim:
	iverilog -g2012 -o $(OUT) $(SRCS) $(TB)
	vvp $(OUT)

wave:
	iverilog -g2012 -o $(OUT) $(SRCS) $(TB)
	vvp $(OUT)
	gtkwave tb_loco_ans.vcd &

lint:
	verilator --lint-only -Wall $(SRCS)

synth_yosys:
	yosys -p " \
	  read_verilog $(SRCS); \
	  synth -top loco_ans_encoder_top; \
	  dfflibmap -liberty /usr/share/yosys/ice40/cells_ff.v; \
	  abc -liberty /usr/share/yosys/ice40/cells_latch.v; \
	  stat; \
	  write_verilog synth_loco_ans.v"

synth_vivado:
	vivado -mode batch -source synth_vivado.tcl

clean:
	rm -f $(OUT) *.vcd synth_loco_ans.v *.log *.jou

.PHONY: sim wave lint synth_yosys synth_vivado clean
