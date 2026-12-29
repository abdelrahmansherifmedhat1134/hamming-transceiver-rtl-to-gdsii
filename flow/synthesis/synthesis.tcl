source Synthesis/Common/Scripts/paths.tcl
# SS synthesis and frequency experiments.
# The master runs each stage in a separate DC session.
if {![info exists STAGE]} {set STAGE initial}
switch $STAGE {
    initial {
        set CORNER SS
        if {![info exists CLK_PERIOD]} {
            set CLK_PERIOD 2.0
        }
        source Synthesis/Common/Scripts/common.tcl
        set OUT_DIR [file join [stage_dir HOLD_FIXED] Outputs]
        set RPT_DIR [file join [stage_dir HOLD_FIXED] Reports]
        set ELAB_DIR [file join [stage_dir ELABORATED] Outputs]
        file mkdir $OUT_DIR $RPT_DIR $ELAB_DIR
        file mkdir Synthesis/Common/Work/DC/Initial/$CORNER
        define_design_lib WORK -path $PROJECT_PATH/Synthesis/Common/Work/DC/Initial/$CORNER
        # Read RTL
        analyze -format verilog -library WORK Synthesis/Common/RTL/Tx.v
        analyze -format verilog -library WORK Synthesis/Common/RTL/Rx.v
        analyze -format verilog -library WORK Synthesis/Common/RTL/transceiver_top.v
        elaborate $TOP -library WORK
        current_design $TOP
        link
        check_design
        write -format ddc -hierarchy -output $ELAB_DIR/elaborated.ddc
        # Apply operating conditions and constraints
        set_operating_conditions $OP_COND
        apply_timing
        # Initial synthesis
        compile -map_effort medium
        report_qor > $RPT_DIR/baseline_qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/baseline_setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/baseline_hold.rpt
        # Fix hold violations
        set_fix_hold [get_clocks CLK]
        compile -incremental_mapping -map_effort medium
        # Generate reports
        report_area > $RPT_DIR/hold_fixed_area.rpt
        report_qor > $RPT_DIR/hold_fixed_qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/hold_fixed_setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/hold_fixed_hold.rpt
        report_constraint -all_violators > $RPT_DIR/hold_fixed_violations.rpt
        check_design > $RPT_DIR/hold_fixed_check.rpt
        # Save synthesized design
        write -format ddc -hierarchy -output $OUT_DIR/hold_fixed.ddc
        write -format verilog -hierarchy -output $OUT_DIR/hold_fixed_netlist.v
        write_sdc $OUT_DIR/hold_fixed.sdc
        puts "SYNTHESIS COMPLETED: $CORNER"
    }
    frequency {
        set CORNER SS
        source Synthesis/Common/Scripts/common.tcl
        set OUT_DIR [file join [stage_dir MAX_SPEED] Outputs]
        set RPT_DIR [file join [stage_dir MAX_SPEED] Reports]
        set ELAB_DIR [file join [stage_dir ELABORATED] Outputs]
        file mkdir $OUT_DIR $RPT_DIR
        set PERIODS {1.5 1.2 1.0}
        set FINAL_PERIOD 1.295
        set OPERATIONAL_PERIOD 1.35
        # Frequency experiments
        foreach PERIOD $PERIODS {
            remove_design -all
            read_ddc $ELAB_DIR/elaborated.ddc
            current_design $TOP
            link
            set_operating_conditions $OP_COND
            set CLK_PERIOD $PERIOD
            apply_timing
            set_fix_hold [get_clocks CLK]
            compile -map_effort high
            report_qor > $RPT_DIR/frequency_${PERIOD}_qor.rpt
            report_area > $RPT_DIR/frequency_${PERIOD}_area.rpt
            report_timing -delay_type max -max_paths 10 -significant_digits 4 \
                > $RPT_DIR/frequency_${PERIOD}_setup.rpt
            report_timing -delay_type min -max_paths 10 -significant_digits 4 \
                > $RPT_DIR/frequency_${PERIOD}_hold.rpt
        }
        # Check previously achieved maximum-frequency target
        remove_clock [get_clocks CLK]
        set CLK_PERIOD $FINAL_PERIOD
        apply_timing
        report_qor > $RPT_DIR/max_speed_qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 > $RPT_DIR/max_speed_setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 > $RPT_DIR/max_speed_hold.rpt
        report_constraint -all_violators > $RPT_DIR/max_speed_violations.rpt
        write -format ddc -hierarchy -output $OUT_DIR/max_speed.ddc
        write -format verilog -hierarchy -output $OUT_DIR/max_speed_netlist.v
        write_sdc $OUT_DIR/max_speed.sdc
        # Check operational frequency
        set OUT_DIR [file join [stage_dir OPERATIONAL_SPEED] Outputs]
        set RPT_DIR [file join [stage_dir OPERATIONAL_SPEED] Reports]
        file mkdir $OUT_DIR $RPT_DIR
        remove_clock [get_clocks CLK]
        set CLK_PERIOD $OPERATIONAL_PERIOD
        apply_timing
        report_qor > $RPT_DIR/operational_speed_qor.rpt
        report_timing -delay_type max -max_paths 10 -significant_digits 4 \
            > $RPT_DIR/operational_speed_setup.rpt
        report_timing -delay_type min -max_paths 10 -significant_digits 4 \
            > $RPT_DIR/operational_speed_hold.rpt
        report_constraint -all_violators > $RPT_DIR/operational_speed_violations.rpt
        write -format ddc -hierarchy -output $OUT_DIR/operational_speed.ddc
        write -format verilog -hierarchy -output $OUT_DIR/operational_speed_netlist.v
        write_sdc $OUT_DIR/operational_speed.sdc
        puts "FREQUENCY EXPERIMENTS COMPLETED: $CORNER"
    }
    default {error "Invalid synthesis stage: $STAGE"}
}
