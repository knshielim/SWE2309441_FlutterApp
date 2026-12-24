"""Compare heart rate and movement in public recordings of five dogs (Section 5.7.4).

Data: Garcia-Loya et al. (2025), https://doi.org/10.1016/j.patrec.2025.06.018
1. Download "Feature CSVs.zip" from
   https://github.com/eliafg/Automatic-Canine-Emotion-Recognition-Through-Multimodal-Approach-DATASET-
2. Unzip it, then run:  python check_stress_rule.py "path/to/Feature CSVs"
"""
import sys
from pathlib import Path

import pandas as pd

folder = Path(sys.argv[1] if len(sys.argv) > 1 else "Feature CSVs")
vitals = pd.read_csv(folder / "Phys_combined_features.csv")
movement = pd.read_csv(folder / "IMU_features.csv")

print(f"Vital sign windows: {len(vitals)}   Movement windows: {len(movement)}\n")
table = pd.DataFrame({
    "HR windows": vitals.groupby("TrialName").size(),
    "Mean HR (bpm)": vitals.groupby("TrialName")["HR_Mean"].mean().round(1),
    "Median movement": movement.groupby("TrialName")["AccTotal_Mean"].median().round(2),
})
print(table.to_string())
