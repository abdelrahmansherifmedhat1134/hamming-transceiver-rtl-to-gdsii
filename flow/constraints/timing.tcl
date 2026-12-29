# Apply timing constraints after loading the design.
proc apply_timing {} {
    uplevel 1 {
        create_clock -name CLK -period $CLK_PERIOD [get_ports clk]
        set_clock_uncertainty 0.05 [get_clocks CLK]
        set_clock_transition 0.05 [get_clocks CLK]
        set DATA_INPUTS [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
        set_input_delay -clock CLK -max 0.2 $DATA_INPUTS
        set_input_delay -clock CLK -min 0.0 $DATA_INPUTS
        set_output_delay -clock CLK -max 0.2 [all_outputs]
        set_output_delay -clock CLK -min 0.0 [all_outputs]
        set_input_transition 0.1 $DATA_INPUTS
        set_input_transition 0.1 [get_ports rst_n]
        set_load 5.0 [all_outputs]
    }
}

