
############### Restore ICC Session ###################

set design transceiver_top
set sc_dir $::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12
set lib_dir $sc_dir/lib/Front_End/Liberty/NLDM

set_app_var search_path [concat $search_path $lib_dir]
set_app_var target_library NangateOpenCellLibrary_ss0p95v125c.db
set_app_var link_library "* NangateOpenCellLibrary_ss0p95v125c.db"

set_min_library NangateOpenCellLibrary_ss0p95v125c.db -min_version NangateOpenCellLibrary_ff1p25v0c.db

open_mw_lib ./$design
open_mw_cel ${design}_6_routed_all_eco_v2

save_mw_cel -as ${design}_ff_branch_eco

close_mw_cel
open_mw_cel ${design}_ff_branch_eco

set_pnet_options -complete {metal2}

############### ECO 6: Final FF Hold ##################

report_timing -delay_type max -through [get_pins u_rx/U87/A] -max_paths 3 -significant_digits 6

report_timing -delay_type min -through [get_pins u_rx/U87/A] -max_paths 3 -significant_digits 6

insert_buffer -new_cell_names FF_HOLD_BUF -new_net_names FF_HOLD_NET [get_pins u_rx/U87/A] NangateOpenCellLibrary_ss0p95v125c/BUF_X1

legalize_placement -incremental

derive_pg_connection -power_net VDD -ground_net VSS -power_pin VDD -ground_pin VSS

route_zrt_eco -open_net_driven true

report_timing -delay_type max -max_paths 10 -significant_digits 6
report_timing -delay_type min -max_paths 10 -significant_digits 6

save_mw_cel -as ${design}_6_routed_all_eco_v3

############### Chip Finishing ####################

insert_stdcell_filler -cell_without_metal {FILLCELL_X32 FILLCELL_X16 FILLCELL_X8 FILLCELL_X4 FILLCELL_X2 FILLCELL_X1} -connect_to_power VDD -connect_to_ground VSS

derive_pg_connection -power_net VDD -ground_net VSS -power_pin VDD -ground_pin VSS

route_zrt_eco -open_net_driven true
insert_zrt_redundant_vias
route_zrt_detail -incremental true -initial_drc_from_input true

set_pnet_options -partial {metal2}

save_mw_cel -as ${design}_12_eco_v3_final

close_mw_cel
open_mw_cel ${design}_12_eco_v3_final


############### Naming and Export ####################

define_name_rules no_case -case_insensitive
change_names -rule no_case -hierarchy
change_names -rule verilog -hierarchy

set verilogout_no_tri true
set verilogout_equation false

save_mw_cel

write_verilog -pg -no_physical_only_cells Outputs/${design}_icc.v

write_verilog -no_physical_only_cells Outputs/${design}_icc_nopg.v

extract_rc

write_parasitics -output Outputs/${design}.spef


############### Final Verification ####################

verify_zrt_route > Reports/final_drc.rpt

verify_lvs -ignore_floating_port -ignore_floating_net -check_open_locator -check_short_locator > Reports/final_lvs.rpt

verify_pg_nets > Reports/final_pg.rpt

check_legality > Reports/final_legality.rpt

check_routeability >> Reports/final_legality.rpt

report_qor > Reports/pnr_qor.rpt

report_design_physical -all -verbose > Reports/pnr_physical.rpt

report_area > Reports/pnr_area.rpt

report_power -nosplit > Reports/pnr_power.rpt

report_congestion > Reports/pnr_congestion.rpt

report_timing -delay_type max -max_paths 1 -significant_digits 6 > Reports/pnr_timing_setup.rpt

report_timing -delay_type min -max_paths 1 -significant_digits 6 > Reports/pnr_timing_hold.rpt


############### GDS Export ####################

set_write_stream_options -map_layer $sc_dir/tech/strmout/FreePDK45_10m_gdsout.map -output_filling fill -child_depth 20 -output_outdated_fill -output_pin {text geometry}

save_mw_cel
close_mw_cel

write_stream -lib $design -format gds -cells ${design}_12_eco_v3_final Outputs/${design}.gds

close_mw_lib

puts "PHYSICAL DESIGN COMPLETED"

exit
