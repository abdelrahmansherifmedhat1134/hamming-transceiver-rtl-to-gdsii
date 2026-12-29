source Synthesis/Common/Scripts/paths.tcl
# Independent timing, area and power analysis
if {![info exists CORNER]} {
    set CORNER SS
}
if {![info exists DESIGN_TYPE]} {
    set DESIGN_TYPE LOW_POWER
}
set CLK_PERIOD 1.35
source Synthesis/Common/Scripts/common.tcl
set OUT_DIR [file join [stage_dir $DESIGN_TYPE] Outputs]
set RPT_DIR [file join [stage_dir $DESIGN_TYPE] Reports $CORNER]
file mkdir $OUT_DIR
file mkdir $RPT_DIR
switch $DESIGN_TYPE {
    MULTI_CORNER {
        set NETLIST_NAME final_common
    }
    LOW_POWER {
        set NETLIST_NAME low_power
    }
    default {
        error "Invalid design type"
    }
}
# Read the existing synthesized netlist
read_verilog [list $OUT_DIR/${NETLIST_NAME}_netlist.v]
current_design $TOP
link
check_design
# Select analysis corner
set_operating_conditions $OP_COND
apply_timing
apply_activity
# Generate reports
report_area > $RPT_DIR/area.rpt
report_qor > $RPT_DIR/qor.rpt
report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/setup.rpt
report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/hold.rpt
report_constraint -all_violators > $RPT_DIR/violations.rpt
report_power -analysis_effort high > $RPT_DIR/power.rpt
report_saif > $RPT_DIR/switching_activity.rpt
check_timing > $RPT_DIR/timing_check.rpt
check_design > $RPT_DIR/check_design.rpt
# Generate corner-specific SDF
write_sdf $OUT_DIR/${NETLIST_NAME}_${CORNER}.sdf
puts "ANALYSIS COMPLETED: $DESIGN_TYPE $CORNER"
