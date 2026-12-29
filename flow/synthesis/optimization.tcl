source Synthesis/Common/Scripts/paths.tcl
# Optimize the SS design using FF for minimum-delay checks.
# Keep the two stages in separate DC sessions.
if {![info exists STAGE]} {set STAGE multi_corner}
switch $STAGE {
    multi_corner {
        # Multi-corner setup and hold optimization
        set CORNER SS
        set CLK_PERIOD 1.35
        source Synthesis/Common/Scripts/common.tcl
        set OUT_DIR [file join [stage_dir MULTI_CORNER] Outputs]
        set RPT_DIR [file join [stage_dir MULTI_CORNER] Reports]
        file mkdir $OUT_DIR
        file mkdir $RPT_DIR
        # Configure maximum and minimum libraries
        set_min_library $SS_LIB -min_version $FF_LIB
        # Read SS operational-speed netlist
        read_verilog [file join [stage_dir OPERATIONAL_SPEED] Outputs operational_speed_netlist.v]
        current_design $TOP
        link
        check_design
        # Worst-case setup and best-case hold analysis
        set_operating_conditions -analysis_type bc_wc \
            -max slow -min fast \
            -max_library NangateOpenCellLibrary_ss0p95v125c -min_library NangateOpenCellLibrary_ff1p25v0c
        apply_timing
        # Fix hold violations
        set_fix_hold [get_clocks CLK]
        compile -incremental_mapping -map_effort medium
        # Generate reports
        report_area > $RPT_DIR/area.rpt
        report_qor > $RPT_DIR/qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/hold.rpt
        report_constraint -all_violators > $RPT_DIR/violations.rpt
        check_timing > $RPT_DIR/timing_check.rpt
        check_design > $RPT_DIR/check_design.rpt
        # Save common design
        write -format ddc -hierarchy -output $OUT_DIR/final_common.ddc
        write -format verilog -hierarchy -output $OUT_DIR/final_common_netlist.v
        write_sdc $OUT_DIR/final_common.sdc
        puts "MULTI-CORNER OPTIMIZATION COMPLETED"
    }
    low_power {
        # Dynamic and leakage power optimization
        set CORNER SS
        set CLK_PERIOD 1.35
        source Synthesis/Common/Scripts/common.tcl
        set OUT_DIR [file join [stage_dir LOW_POWER] Outputs]
        set RPT_DIR [file join [stage_dir LOW_POWER] Reports]
        file mkdir $OUT_DIR
        file mkdir $RPT_DIR
        # Configure SS setup and FF hold libraries
        set_min_library $SS_LIB -min_version $FF_LIB
        # Load common synthesized design
        read_ddc [file join [stage_dir MULTI_CORNER] Outputs final_common.ddc]
        current_design $TOP
        link
        check_design
        set_operating_conditions -analysis_type bc_wc \
            -max slow -min fast \
            -max_library NangateOpenCellLibrary_ss0p95v125c -min_library NangateOpenCellLibrary_ff1p25v0c
        # Apply switching activity
        apply_activity
        # Baseline power
        report_power -analysis_effort high > $RPT_DIR/power_before.rpt
        # Power optimization
        set_max_dynamic_power 0
        set_max_leakage_power 0
        set_fix_hold [get_clocks CLK]
        compile -incremental_mapping -map_effort high
        # Remove artificial optimization targets
        remove_attribute [current_design] max_dynamic_power
        remove_attribute [current_design] max_leakage_power
        # Generate reports
        report_power -analysis_effort high > $RPT_DIR/power_after.rpt
        report_area > $RPT_DIR/area.rpt
        report_qor > $RPT_DIR/qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/hold.rpt
        report_constraint -all_violators > $RPT_DIR/violations.rpt
        report_saif > $RPT_DIR/switching_activity.rpt
        check_design > $RPT_DIR/check_design.rpt
        # Save optimized implementation
        write -format ddc -hierarchy -output $OUT_DIR/low_power.ddc
        write -format verilog -hierarchy -output $OUT_DIR/low_power_netlist.v
        write_sdc $OUT_DIR/low_power.sdc
        puts "LOW POWER OPTIMIZATION COMPLETED"
    }
    default {error "Invalid optimization stage: $STAGE"}
}
