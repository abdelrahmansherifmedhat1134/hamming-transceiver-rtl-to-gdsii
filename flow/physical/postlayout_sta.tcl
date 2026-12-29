# Design setup
set design transceiver_top
set corner $env(STA_CORNER)
set check $env(STA_CHECK)

set libdir $::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM

# Select operating corner
switch $corner {
    SS {
        set lib NangateOpenCellLibrary_ss0p95v125c
        set op slow
    }
    TT {
        set lib NangateOpenCellLibrary_tt1p1v25c
        set op typical
    }
    FF {
        set lib NangateOpenCellLibrary_ff1p25v0c
        set op fast
    }
    default {
        error "Invalid operating corner"
    }
}

# Select parasitics and timing check
if {$check eq "setup"} {
    set delay max
} elseif {$check eq "hold"} {
    set delay min
} else {
    error "Invalid timing check"
}

set_app_var link_path [list * $libdir/${lib}.db]

read_verilog Outputs/${design}_icc_nopg.v
current_design $design
link_design $design

# Preserve timing constraints but replace synthesis
# operating conditions and estimated wire-load settings
set src [open ../Synthesis/06_Low_Power_Final_Synthesis_Design/Outputs/low_power.sdc r]
set dst [open Logs/postlayout_constraints.sdc w]

set cmd ""

while {[gets $src line] >= 0} {
    append cmd $line "\n"

    if {[info complete $cmd]} {
        if {![regexp {^\s*(set_operating_conditions|set_min_library|set_wire_load_model|set_wire_load_mode|set_wire_load_selection_group)(\s|$)} $cmd]} {
            puts -nonewline $dst $cmd
        } else {
            puts "Replacing synthesis setting: $cmd"
        }
        set cmd ""
    }
}

close $src
close $dst

# Apply constraints and extracted parasitics
read_sdc Logs/postlayout_constraints.sdc
set_driving_cell -lib_cell BUF_X16 -pin Z [get_ports clk]

set_operating_conditions -library $lib $op

read_parasitics Outputs/${design}.spef.${delay}

set_propagated_clock [all_clocks]

update_timing

# Verification
report_clock
check_timing -verbose
report_annotated_parasitics
report_analysis_coverage
report_constraint -all_violators

# Save important timing report
report_timing -delay_type $delay \
    -max_paths 10 -slack_lesser_than 100 -significant_digits 6 \
    > Reports/postlayout_${corner}_${check}.rpt

puts "COMPLETED: $corner $check"

exit
