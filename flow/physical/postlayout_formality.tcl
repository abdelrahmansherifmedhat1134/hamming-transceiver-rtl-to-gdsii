set design transceiver_top

set lib_dir $::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM

read_db $lib_dir/NangateOpenCellLibrary_ss0p95v125c.db

read_verilog -r ../Synthesis/06_Low_Power_Final_Synthesis_Design/Outputs/low_power_netlist.v

set_top r:/WORK/$design

read_verilog -i Outputs/transceiver_top_icc_nopg.v

set_top i:/WORK/$design

match
verify

report_unmatched_points
report_failing_points

exit
