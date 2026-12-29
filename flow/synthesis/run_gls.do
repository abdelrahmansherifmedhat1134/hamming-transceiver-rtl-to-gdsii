# Automated gate-level simulation
onerror {quit -code 1 -f}
set ROOT $env(ASIC_PROJECT_ROOT)
source [file join $ROOT Synthesis Common Scripts paths.tcl]
set DESIGN_TYPE $env(DESIGN_TYPE)
set CORNER $env(CORNER)
switch $DESIGN_TYPE {
    MULTI_CORNER {
        set NAME final_common
    }
    LOW_POWER {
        set NAME low_power
    }
    default {
        error "Invalid design type"
    }
}
set BASE [file join $ROOT [stage_dir $DESIGN_TYPE] Outputs]
set WAVE_DIR [file join $ROOT [stage_dir $DESIGN_TYPE] GLS Waves]
set SIM_LIB auto_${DESIGN_TYPE}_${CORNER}
file mkdir $WAVE_DIR
# Convert recovery/removal timing checks
set SRC $BASE/${NAME}_${CORNER}.sdf
set DST $BASE/${NAME}_${CORNER}_RECREM.sdf
set FP [open $SRC r]
set ORIGINAL [read $FP]
close $FP
set PATTERN {\(RECOVERY\s+\(posedge RN\)\s+\(posedge CK\)\s+(\([^()]+\))\s*\)\s*\(HOLD\s+\(posedge RN\)\s+\(posedge CK\)\s+(\([^()]+\))\s*\)}
set COUNT [regsub -all $PATTERN $ORIGINAL {(RECREM (posedge RN) (posedge CK) \1 \2)} \
    CONVERTED]
if {$COUNT != 33} {
    error "Unexpected SDF conversion count: $COUNT"
}
set FP [open $DST w]
puts -nonewline $FP $CONVERTED
close $FP
puts "SDF conversion completed: $COUNT pairs"
# Create simulation library
if {![file exists $SIM_LIB]} {
    vlib $SIM_LIB
}
vmap $SIM_LIB $SIM_LIB
# Compile files
vlog -work $SIM_LIB -timescale 1ns/1ps +define+NTC+RECREM \
    [file join $ROOT Synthesis Common Testbench GLS Library NangateOpenCellLibrary.v]
vlog -work $SIM_LIB -timescale 1ns/1ps $BASE/${NAME}_netlist.v
vlog -work $SIM_LIB [file join $ROOT Synthesis Common Testbench tb_transceiver.v]
# Run gate-level simulation
vsim -novopt -t 1ps -wlf $WAVE_DIR/GLS_${CORNER}.wlf \
    -sdftyp /tb_transceiver/dut=$DST ${SIM_LIB}.tb_transceiver
log -r sim:/tb_transceiver/*
run -all
quit -f
