set PROJECT_PATH [file dirname [file dirname [file dirname [file dirname [file normalize [info script]]]]]]
cd $PROJECT_PATH
set env(ASIC_PROJECT_ROOT) $PROJECT_PATH
source Synthesis/Common/Scripts/paths.tcl
# Run each Synopsys stage in a fresh session
proc run_stage {TOOL SCRIPT VARIABLES TAG} {
    if {$TAG eq "synthesis_SS"} {
        set STAGE_NAME HOLD_FIXED
    } elseif {$TAG eq "frequency_SS"} {
        set STAGE_NAME MAX_SPEED
    } elseif {[string match -nocase *MULTI_CORNER* $TAG]} {
        set STAGE_NAME MULTI_CORNER
    } elseif {[string match -nocase *LOW_POWER* $TAG]} {
        set STAGE_NAME LOW_POWER
    } else {
        error "No log destination for $TAG"
    }
    set DRIVER Synthesis/Common/Work/drivers/${TAG}.tcl
    set LOG [file join [stage_dir $STAGE_NAME] Logs ${TAG}.log]
    file mkdir [file dirname $DRIVER] [file dirname $LOG]
    set FP [open $DRIVER w]
    foreach {NAME VALUE} $VARIABLES {
        puts $FP [list set $NAME $VALUE]
    }
    puts $FP "if {\[catch {source Synthesis/Common/Scripts/$SCRIPT} MSG\]} {"
    puts $FP {    puts stderr $MSG}
    puts $FP {    exit 1}
    puts $FP "}"
    puts $FP "exit"
    close $FP
    puts "Running: $TAG"
    if {[catch {
        exec $TOOL -f $DRIVER > $LOG 2>@1
    } MSG]} {
        error "Stage failed: $TAG. Check $LOG"
    }
    puts "Finished: $TAG"
}
# Automatic timing verification
proc check_timing_report {FILE} {
    set FP [open $FILE r]
    set CONTENT [read $FP]
    close $FP
    if {[regexp {slack\s+\(VIOLATED\)} $CONTENT]} {
        error "TIMING FAILED: $FILE"
    }
    if {![regexp {slack\s+\(MET\)} $CONTENT]} {
        error "NO VALID TIMING RESULTS: $FILE"
    }
    puts "TIMING PASSED: $FILE"
}
proc check_saved_timing {} {
    # Check maximum and operational frequencies
    foreach SPEED {max_speed operational_speed} {
        set DIR [file join [stage_dir [string toupper $SPEED]] Reports]
        foreach TYPE {setup hold} {
            check_timing_report [file join $DIR ${SPEED}_${TYPE}.rpt]
        }
    }
    # Check both synthesized designs at all corners
    foreach DESIGN_TYPE {MULTI_CORNER LOW_POWER} {
        foreach CORNER {SS TT FF} {
            set DIR [file join [stage_dir $DESIGN_TYPE] Reports $CORNER]
            check_timing_report $DIR/setup.rpt
            check_timing_report $DIR/hold.rpt
            set FP [open $DIR/violations.rpt r]
            set CONTENT [read $FP]
            close $FP
            if {[string first "This design has no violated constraints." $CONTENT] == -1} {
                error "CONSTRAINT VIOLATIONS: $DIR"
            }
            puts "CONSTRAINTS PASSED: $DESIGN_TYPE $CORNER"
        }
    }
    puts "ALL TIMING CHECKS PASSED"
}
# Check saved Formality and GLS evidence; does not invoke either tool.
proc check_saved_verification {} {
    foreach DESIGN_TYPE {MULTI_CORNER LOW_POWER} {
        set DIR [stage_dir $DESIGN_TYPE]
        set FP [open [file join $DIR Formality verification_status.rpt] r]
        set DATA [read $FP]
        close $FP
        if {![regexp {Status:\s+SUCCEEDED} $DATA] ||
            ![regexp {Passing Points:\s+73} $DATA] ||
            ![regexp {Failing Points:\s+0} $DATA] ||
            ![regexp {Aborted Points:\s+0} $DATA] ||
            ![regexp {Unverified Points:\s+0} $DATA]} {
            error "Saved Formality verification failed: $DESIGN_TYPE"
        }
        puts "SAVED FORMALITY PASSED: $DESIGN_TYPE"
        foreach CORNER {SS TT FF} {
            set FP [open [file join $DIR GLS Logs GLS_${CORNER}.log] r]
            set DATA [read $FP]
            close $FP
            if {![string match "*ALL TESTS PASSED*" $DATA] ||
                ![string match "*SDF Backannotation Successfully Completed*" $DATA] ||
                ![regexp {Passed\s*:\s*38} $DATA] ||
                ![regexp {Errors\s*:\s*0} $DATA] ||
                [regexp -nocase {timing violation|\*\* error:} $DATA]} {
                error "Saved GLS verification failed: $DESIGN_TYPE $CORNER"
            }
            puts "SAVED GLS PASSED: $DESIGN_TYPE $CORNER"
        }
    }
}

# Check retained reports without starting the EDA tools.
if {[lsearch -exact $argv --check-only] != -1} {
    check_saved_timing
    check_saved_verification
    puts "ALL SAVED SYNTHESIS CHECKS PASSED"
    exit
}
file mkdir Synthesis/Common/Work/drivers
if {[lsearch -exact $argv --gls-only] == -1} {
    # Synthesis and optimization (SS mapping, FF min library).
    run_stage dc_shell synthesis.tcl {STAGE initial CLK_PERIOD 2.0} synthesis_SS
    run_stage dc_shell synthesis.tcl {STAGE frequency} frequency_SS
    run_stage dc_shell optimization.tcl {STAGE multi_corner} multi_corner
    run_stage dc_shell optimization.tcl {STAGE low_power} low_power
    # Stage 5: Independent timing and power analysis
    foreach DESIGN_TYPE {MULTI_CORNER LOW_POWER} {
        foreach CORNER {SS TT FF} {
            run_stage dc_shell analysis.tcl [list DESIGN_TYPE $DESIGN_TYPE CORNER $CORNER] \
                analysis_${DESIGN_TYPE}_${CORNER}
        }
    }
    # Stage 6: Formal verification
    foreach DESIGN_TYPE {MULTI_CORNER LOW_POWER} {
        run_stage fm_shell formality.tcl [list DESIGN_TYPE $DESIGN_TYPE] \
            formality_$DESIGN_TYPE
    }
}
check_saved_timing
# Stage 7: Gate-level simulation
set env(MGLS_LICENSE_FILE) /usr/MentorGraphics/modelsim6/license.dat:/usr/local/Mentor/Calibre2011/x86_cal_2011.2_34.26/lic/license.dat
set GLS_WORK [file join $PROJECT_PATH Synthesis Common Work GLS]
file mkdir $GLS_WORK
file copy -force [file join $PROJECT_PATH Synthesis Common Testbench GLS modelsim.ini] [file join $GLS_WORK modelsim.ini]
cd $GLS_WORK
foreach DESIGN_TYPE {MULTI_CORNER LOW_POWER} {
    set GLS_LOG_DIR [file join $PROJECT_PATH [stage_dir $DESIGN_TYPE] GLS Logs]
    file mkdir $GLS_LOG_DIR
    foreach CORNER {SS TT FF} {
        set env(DESIGN_TYPE) $DESIGN_TYPE
        set env(CORNER) $CORNER
        set LOG [file join $GLS_LOG_DIR GLS_${CORNER}.log]
        puts "Running GLS: $DESIGN_TYPE $CORNER"
        if {[catch {
            exec vsim -c -l $LOG -do [list do [file join $PROJECT_PATH Synthesis Common Scripts run_gls.do]] \
                > ${LOG}.console 2>@1
        } MSG]} {
            error "GLS execution failed. Check $LOG"
        }
        set FP [open $LOG r]
        set CONTENT [read $FP]
        close $FP
        if {
            ![string match "*ALL TESTS PASSED*" $CONTENT] ||
            ![string match "*SDF Backannotation Successfully Completed*" $CONTENT] ||
            ![regexp {Passed\s*:\s*38} $CONTENT] ||
            ![regexp {Errors\s*:\s*0} $CONTENT] ||
            [regexp -nocase {timing violation|\*\* error:} $CONTENT]
        } {
            error "GLS verification failed. Check $LOG"
        }
        puts "GLS PASSED: $DESIGN_TYPE $CORNER"
    }
}
cd $PROJECT_PATH
check_saved_verification
puts "======================================"
puts "ALL SYNTHESIS AND VERIFICATION STAGES EXECUTED"
puts "REVIEW TIMING AND POWER REPORTS"
puts "======================================"
