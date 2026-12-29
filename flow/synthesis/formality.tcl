source Synthesis/Common/Scripts/paths.tcl
# Formal equivalence verification
set LIB_PATH $::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM
if {![info exists DESIGN_TYPE]} {
    set DESIGN_TYPE LOW_POWER
}
set RPT_DIR [file join [stage_dir $DESIGN_TYPE] Formality]
file mkdir $RPT_DIR
switch $DESIGN_TYPE {
    MULTI_CORNER {
        set NETLIST [file join [stage_dir MULTI_CORNER] Outputs final_common_netlist.v]
    }
    LOW_POWER {
        set NETLIST [file join [stage_dir LOW_POWER] Outputs low_power_netlist.v]
    }
    default {
        error "Invalid design type"
    }
}
# Read standard cell library
read_db $LIB_PATH/NangateOpenCellLibrary_ss0p95v125c.db
# Reference RTL design
read_verilog -r Synthesis/Common/RTL/Tx.v
read_verilog -r Synthesis/Common/RTL/Rx.v
read_verilog -r Synthesis/Common/RTL/transceiver_top.v
set_top r:/WORK/transceiver_top
# Implementation netlist
read_verilog -i [list $NETLIST]
set_top i:/WORK/transceiver_top
# Formal verification
report_black_boxes
match
set VERIFIED [verify]
# Save verification reports
report_status > $RPT_DIR/verification_status.rpt
report_passing_points > $RPT_DIR/passing_points.rpt
report_failing_points > $RPT_DIR/failing_points.rpt
report_matched_points > $RPT_DIR/matched_points.rpt
report_unmatched_points > $RPT_DIR/unmatched_points.rpt
report_black_boxes > $RPT_DIR/black_boxes.rpt
if {$VERIFIED != 1} {
    error "FORMAL VERIFICATION FAILED"
}
puts "FORMAL VERIFICATION COMPLETED: $DESIGN_TYPE"
