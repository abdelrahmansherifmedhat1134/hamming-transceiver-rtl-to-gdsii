# Project configuration
# The DC drivers run from the project directory.
set PROJECT_PATH [pwd]
set LIB_PATH $::env(HOME)/ref_flow_before/standard_cell_libraries/NangateOpenCellLibrary_PDKv1_3_v2010_12/lib/Front_End/Liberty/NLDM
set TOP transceiver_top
set SS_LIB NangateOpenCellLibrary_ss0p95v125c.db
set TT_LIB NangateOpenCellLibrary_tt1p1v25c.db
set FF_LIB NangateOpenCellLibrary_ff1p25v0c.db
set_app_var search_path [concat $search_path [list $PROJECT_PATH/Synthesis/Common/RTL $LIB_PATH]]
switch $CORNER {
    SS {
        set LIB_FILE $SS_LIB
        set OP_COND slow
    }
    TT {
        set LIB_FILE $TT_LIB
        set OP_COND typical
    }
    FF {
        set LIB_FILE $FF_LIB
        set OP_COND fast
    }
    default {
        error "Invalid corner"
    }
}
set_app_var target_library $LIB_FILE
set_app_var link_library [list * $target_library]
file mkdir $PROJECT_PATH/Synthesis/Common/Work/DC/$CORNER
define_design_lib WORK -path $PROJECT_PATH/Synthesis/Common/Work/DC/$CORNER

source Synthesis/Common/Constraints/timing.tcl

# Apply assumed activity before power analysis.
proc apply_activity {} {
    uplevel 1 {
        set DATA_INPUTS [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
        set_switching_activity -static_probability 0.5 \
            -toggle_rate 0.2 -base_clock CLK $DATA_INPUTS
        set_switching_activity -static_probability 1.0 \
            -toggle_rate 0.0 [get_ports rst_n]
        set_switching_activity -static_probability 0.5 \
            -toggle_rate 2.0 -base_clock CLK [get_ports clk]
        set_switching_activity -static_probability 0.5 \
            -toggle_rate 0.2 -base_clock CLK -type registers -hierarchy
    }
}
