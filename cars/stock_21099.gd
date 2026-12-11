extends RefCounted

# ВАЗ-21099 1.5i, 210992-21. SI except tyre sizes and engine RPM.
const CURB_KG := 970.0
const DRIVER_KG := 75.0
const WHEELBASE := 2.46
const TYRE_WIDTH_MM := 175.0
const ASPECT := 0.70
const RIM_IN := 13.0
const FREE_RADIUS := (RIM_IN * 25.4 / 2.0 + TYRE_WIDTH_MM * ASPECT) / 1000.0

# Estimates for a stock five-speed manual on level, dry asphalt.
const ROLLING_RADIUS := FREE_RADIUS * 0.975
const RATIOS := [3.636, 1.950, 1.357, 0.941, 0.784]
const FINAL_DRIVE := 3.70
const EFFICIENCY := 0.89
const SHIFT_SECONDS := 0.35
const CLUTCH_RPM := 2200.0
const CLUTCH_NM := 155.0
const FRONT_WEIGHT := 0.60
const CG_HEIGHT := 0.52
const GRIP := 0.91
const SLIDING_GRIP := 0.68
const AXLE_INERTIA := 1.40 # kg m² per pair of wheels
const ROLLING_COEFF := 0.014
const AIR_DENSITY := 1.225
const DRAG_COEFF := 0.41
const AREA := 1.86
