# Shared stage directory map. Call from the project root, or join to ASIC_PROJECT_ROOT.
proc stage_dir {STAGE_NAME} {
    switch -- $STAGE_NAME {
        ELABORATED {return [file join Synthesis {01_Elaborated}]}
        HOLD_FIXED {return [file join Synthesis {02_Hold_Fixed}]}
        MAX_SPEED {return [file join Synthesis {03_Max_Speed}]}
        OPERATIONAL_SPEED {return [file join Synthesis {04_Operational_Speed}]}
        MULTI_CORNER {return [file join Synthesis {05_Multi_Corner}]}
        LOW_POWER {return [file join Synthesis {06_Low_Power_Final_Synthesis_Design}]}
        default {error "Unknown synthesis stage: $STAGE_NAME"}
    }
}
