create_project loco_ans ./vivado_proj -part xc7z020clg400-1 -force

add_files {
    tans_tables.v
    loco_predictor.v
    tans_encoder.v
    tans_decoder.v
    bit_packer.v
    loco_ans_encoder_top.v
    loco_ans_decoder_top.v
}

set_property top loco_ans_encoder_top [current_fileset]

create_clock -period 12.500 -name clk [get_ports clk]

synth_design -top loco_ans_encoder_top -part xc7z020clg400-1 -flatten_hierarchy rebuilt

opt_design
place_design
route_design

report_timing_summary -file timing_report.txt
report_utilization    -file utilization_report.txt
report_power          -file power_report.txt

write_bitstream -force loco_ans.bit
write_verilog   -force loco_ans_netlist.v

puts "Synthesis and implementation complete."
puts "Check timing_report.txt and utilization_report.txt"
