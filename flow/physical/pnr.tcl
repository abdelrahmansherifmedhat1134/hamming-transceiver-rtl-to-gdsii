
############### Design Setup ####################
set design transceiver_top
set sc_dir "$::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12"
set syn_dir "../Synthesis/06_Low_Power_Final_Synthesis_Design/Outputs"
set_app_var search_path "$sc_dir/lib/Front_End/Liberty/NLDM"
set_app_var link_library "* NangateOpenCellLibrary_ss0p95v125c.db"
set_app_var target_library "NangateOpenCellLibrary_ss0p95v125c.db"
set_min_library NangateOpenCellLibrary_ss0p95v125c.db     -min_version NangateOpenCellLibrary_ff1p25v0c.db
create_mw_lib ./${design}     -technology $sc_dir/tech/techfile/milkyway/FreePDK45_10m.tf     -mw_reference_library $sc_dir/lib/Back_End/mdb     -open
check_library
set tlupmax "$sc_dir/tech/rcxt/FreePDK45_10m_Cmax.tlup"
set tlupmin "$sc_dir/tech/rcxt/FreePDK45_10m_Cmin.tlup"
set tech2itf "$sc_dir/tech/rcxt/FreePDK45_10m.map"
set_tlu_plus_files -max_tluplus $tlupmax     -min_tluplus $tlupmin     -tech2itf_map $tech2itf
check_tlu_plus_files
import_designs $syn_dir/low_power_netlist.v     -format verilog -top ${design} -cel ${design}
read_sdc $syn_dir/low_power.sdc
set_operating_conditions -analysis_type bc_wc     -max slow     -max_library NangateOpenCellLibrary_ss0p95v125c     -min fast     -min_library NangateOpenCellLibrary_ff1p25v0c
check_design
report_clock
report_timing -delay_type max -max_paths 1 -significant_digits 4
report_timing -delay_type min -max_paths 1 -significant_digits 4
save_mw_cel -as ${design}_1_imported


############### Floorplanning ####################
create_floorplan -core_utilization 0.50     -core_aspect_ratio 1.0     -start_first_row -flip_first_row     -left_io2core 5.0 -bottom_io2core 5.0     -right_io2core 5.0 -top_io2core 5.0
report_design_physical -all -verbose > Reports/floorplan_utilization.rpt
check_legality
save_mw_cel -as ${design}_2_fp


############### Power Network ####################
derive_pg_connection -power_net VDD -ground_net VSS     -power_pin VDD -ground_pin VSS
set_fp_rail_constraints -set_ring -nets {VDD VSS}     -horizontal_ring_layer {metal5}     -vertical_ring_layer {metal6}     -ring_spacing 0.28 -ring_width 0.42     -ring_offset 0.5 -extend_strap core_ring
set_fp_rail_constraints -add_layer -layer metal4     -direction vertical -max_strap 8 -min_strap 2     -min_width 0.28 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal3     -direction horizontal -max_strap 8 -min_strap 2     -min_width 0.28 -spacing minimum
set_fp_rail_constraints -add_layer -layer metal2     -direction vertical -max_strap 2 -min_strap 2     -min_width 0.28 -spacing minimum
create_fp_virtual_pad -net VDD -point {0.0 10.0}
create_fp_virtual_pad -net VDD -point {39.26 28.0}
create_fp_virtual_pad -net VDD -point {10.0 0.0}
create_fp_virtual_pad -net VDD -point {28.0 38.0}
create_fp_virtual_pad -net VSS -point {0.0 28.0}
create_fp_virtual_pad -net VSS -point {39.26 10.0}
create_fp_virtual_pad -net VSS -point {28.0 0.0}
create_fp_virtual_pad -net VSS -point {10.0 38.0}
synthesize_fp_rail -nets {VDD VSS}     -synthesize_power_plan     -target_voltage_drop 22     -voltage_supply 1.1     -power_budget 1
commit_fp_rail
set_preroute_drc_strategy -max_layer metal6
preroute_standard_cells -fill_empty_rows -remove_floating_pieces
analyze_fp_rail -nets {VDD VSS}     -power_budget 1 -voltage_supply 1.1
file copy -force pna_output/${design}.VPNA.log Reports/power_network.rpt
set_pnet_options -complete {metal2}
create_fp_placement -incremental all
check_legality
verify_pg_nets
save_mw_cel -as ${design}_3_power


############### Placement ####################
check_physical_design -stage pre_place_opt
check_physical_constraints
place_opt
psynopt
check_legality
derive_pg_connection -power_net VDD -ground_net VSS     -power_pin VDD -ground_pin VSS
report_qor > Reports/placement_qor.rpt
report_timing -delay_type max -max_paths 1 -significant_digits 4 > Reports/placement_timing.rpt
report_timing -delay_type min -max_paths 1 -significant_digits 4 >> Reports/placement_timing.rpt
verify_pg_nets
verify_lvs -ignore_floating_port -ignore_floating_net     -check_open_locator -check_short_locator
save_mw_cel -as ${design}_4_placed


############### Clock Tree Synthesis ####################
check_physical_design -stage pre_clock_opt
check_clock_tree
report_clock_tree
set_driving_cell -lib_cell BUF_X16 -pin Z [get_ports clk]
set_clock_tree_options -clock_trees CLK     -target_early_delay 0.1     -target_skew 0.05     -max_capacitance 60     -max_fanout 10     -max_transition 0.14
set_clock_tree_options -clock_trees CLK     -buffer_relocation true     -buffer_sizing true     -gate_relocation true     -gate_sizing true
set_clock_tree_references -references [get_lib_cells */CLKBUF*]
define_routing_rule repair_clock_rule     -widths {metal3 0.14 metal4 0.28 metal5 0.28}     -spacings {metal3 0.14 metal4 0.28 metal5 0.28}
set_clock_tree_options -clock_trees CLK     -routing_rule repair_clock_rule     -layer_list "metal3 metal4 metal5"
set_clock_tree_options -use_default_routing_for_sinks 1
report_clock_tree -settings
clock_opt -only_cts -no_clock_route
set_propagated_clock [all_clocks]
report_clock_tree -summary
report_clock_timing -type summary
report_timing -delay_type max -max_paths 1
report_timing -delay_type min -max_paths 1
set_fix_hold [all_clocks]
clock_opt -only_psyn -no_clock_route
route_group -all_clock_nets
derive_pg_connection -power_net VDD -ground_net VSS     -power_pin VDD -ground_pin VSS
check_legality
verify_pg_nets
report_clock_tree -summary > Reports/cts_summary.rpt
report_clock_timing -type summary >> Reports/cts_summary.rpt
report_timing -delay_type max -max_paths 1 -significant_digits 4 > Reports/cts_timing.rpt
report_timing -delay_type min -max_paths 1 -significant_digits 4 >> Reports/cts_timing.rpt
save_mw_cel -as ${design}_5_cts


############### Routing ####################

close_mw_cel
open_mw_cel ${design}_5_cts

check_physical_design -stage pre_route_opt
check_routeability

set_delay_calculation_options -arnoldi_effort low

set_route_options -groute_timing_driven true -groute_incremental true -track_assign_timing_driven true -same_net_notch check_and_fix

set_si_options -route_xtalk_prevention true -delta_delay true -min_delta_delay true -static_noise true -timing_window true

set_fix_hold [all_clocks]

set_prefer -min [get_lib_cells "*/BUF_X2 */BUF_X1"]
set_fix_hold_options -preferred_buffer

route_opt

derive_pg_connection -power_net VDD -ground_net VSS -power_pin VDD -ground_pin VSS

verify_zrt_route
verify_lvs -ignore_floating_port -ignore_floating_net -check_open_locator -check_short_locator
verify_pg_nets
check_legality

save_mw_cel -as ${design}_6_routed


############### Hold ECO ####################

close_mw_cel
open_mw_cel ${design}_6_routed

save_mw_cel -as ${design}_hold_eco

close_mw_cel
open_mw_cel ${design}_hold_eco

set_pnet_options -complete {metal2}

set eco_pin [get_pins u_tx/tx_busy_reg/D]

if {[sizeof_collection $eco_pin] != 1} {
    error "Cannot identify the hold ECO target pin"
}

insert_buffer -new_cell_names HOLD_ECO_BUF -new_net_names HOLD_ECO_NET $eco_pin NangateOpenCellLibrary_ss0p95v125c/BUF_X1

legalize_placement -incremental

derive_pg_connection -power_net VDD -ground_net VSS -power_pin VDD -ground_pin VSS

route_zrt_eco -open_net_driven true

check_legality
check_routeability
verify_zrt_route
verify_lvs -ignore_floating_port -ignore_floating_net -check_open_locator -check_short_locator
verify_pg_nets

save_mw_cel -as ${design}_6_routed_hold_eco




############### Additional Timing ECOs ###############

proc eco_stage {previous work} {
    global design

    close_mw_cel
    open_mw_cel ${design}_${previous}

    save_mw_cel -as ${design}_${work}
    close_mw_cel
    open_mw_cel ${design}_${work}

    set_pnet_options -complete {metal2}
}

proc eco_complete {checkpoint} {
    global design

    legalize_placement -incremental

    derive_pg_connection -power_net VDD -ground_net VSS -power_pin VDD -ground_pin VSS

    route_zrt_eco -open_net_driven true

    report_timing -delay_type max -max_paths 10 -significant_digits 6
    report_timing -delay_type min -max_paths 10 -significant_digits 6

    save_mw_cel -as ${design}_${checkpoint}
}

# ECO 2: TX setup
eco_stage 6_routed_hold_eco setup_eco

size_cell u_tx/U8 NangateOpenCellLibrary_ss0p95v125c/AND2_X2

eco_complete 6_routed_setup_eco

# ECO 3: RX setup
eco_stage 6_routed_setup_eco rx_setup_eco

size_cell U24 NangateOpenCellLibrary_ss0p95v125c/CLKBUF_X2

eco_complete 6_routed_rx_setup_eco

# ECO 4: RX hold
eco_stage 6_routed_rx_setup_eco rx_hold_eco

insert_buffer -new_cell_names RX_HOLD_BUF -new_net_names RX_HOLD_NET [get_pins u_rx/U120/A] NangateOpenCellLibrary_ss0p95v125c/BUF_X1

eco_complete 6_routed_all_eco

# ECO 5: RX logic setup
eco_stage 6_routed_all_eco rx_logic_eco

size_cell u_rx/U33 NangateOpenCellLibrary_ss0p95v125c/AND2_X2

eco_complete 6_routed_all_eco_v2

close_mw_cel
close_mw_lib

puts "PHYSICAL ECO STAGE 1 COMPLETED"
exit
