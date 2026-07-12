# Telemetry sources

MacPowerMenu reads locally available values and never invents a missing measurement. A field is shown as **Unavailable** when its source is absent or malformed.

| Displayed metric | Primary source | Raw units | Normalization | Reliability notes |
|---|---|---:|---|---|
| Battery percentage | `IOPSGetPowerSourceDescription` current/max capacity | relative units | current ÷ max × 100 | Supported IOKit power-source API |
| Charging state | `AppleSmartBattery` flags, with IOPS fallback | Boolean | charging/full/AC/discharging | Supported IOPS fallback; registry flags are not formally documented |
| Voltage | `AppleSmartBattery.Voltage` | mV | ÷ 1,000 | IORegistry property; validate in Diagnostics |
| Current | `AppleSmartBattery.Amperage` or `InstantAmperage` | signed mA | ÷ 1,000 | IORegistry property; 32-bit wrapped negatives are sign-corrected |
| Battery power | calculated | V and A | volts × signed amps | Positive is charging; negative is discharging |
| Temperature | `AppleSmartBattery.Temperature` | deci-Kelvin | raw ÷ 10 − 273.15 | IORegistry property; implausible results are rejected |
| Time to 100% | `kIOPSTimeToFullChargeKey` | minutes | hours/minutes display | Only valid while charging; −1 means still calculating |
| Time remaining | `kIOPSTimeToEmptyKey` | minutes | hours/minutes display | Only shown while discharging on battery; −1 means still calculating |
| Cycle count | `AppleSmartBattery.CycleCount` | cycles | none | IORegistry property |
| Condition | IOPS health condition plus `PermanentFailureStatus` | text/integer | zero failure status → Normal | Avoids a transient Apple Silicon IOPS health-string mismatch; key availability varies |
| Design capacity | `DesignCapacity` | mAh | none | IORegistry property |
| Full-charge capacity | `AppleRawMaxCapacity` or `MaxCapacity` | mAh | none | IORegistry property; key varies |
| Capacity health | calculated | mAh | full charge ÷ design × 100 | Only present when both capacities are valid |
| Rolling average power | recent battery-power samples | W | arithmetic mean over 1/5/15 minutes | Battery-side power, not wall draw |
| Session energy | integrated battery-power samples | Wh | trapezoidal integration; resets when AC connection changes | Gaps over 60 seconds are ignored |
| Approx. remaining energy | raw current capacity and pack voltage | mAh, V | Ah × current pack voltage | Approximate because battery voltage changes during discharge |
| Charge rate | current and full-charge capacity | A, Ah | absolute current ÷ full capacity | Direction is labeled charging/discharging |
| Cell voltage imbalance | `BatteryData.CellVoltage` | mV | maximum cell − minimum cell | Undocumented IORegistry diagnostic |
| Low Power Mode | `ProcessInfo.isLowPowerModeEnabled` | Boolean | none | Supported Foundation API |
| Thermal state | `ProcessInfo.thermalState` | enum | native label | Supported Foundation API; not a temperature |
| Adapter connected | `IOPSGetProvidingPowerSourceType`, with `ExternalConnected` fallback | Boolean | none | Uses either source to tolerate transient registry disagreement |
| Adapter wattage | `AdapterDetails.Watts` or `AdapterWattage` | W | none | Rated/negotiated input, not actual battery power or wall draw |
| Adapter negotiated voltage | `AdapterDetails.AdapterVoltage` | mV | ÷ 1,000 | Negotiated limit, not proof of live voltage under every adapter mode |
| Adapter negotiated current | `AdapterDetails.Current` | mA | ÷ 1,000 | Current limit, not instantaneous current draw |

## Sign convention

Battery current and battery power preserve the battery's direction. Positive values mean energy is entering the battery. Negative values mean the battery is supplying energy to the Mac. Adapter wattage is always labeled separately because a 96 W adapter does not imply the battery is charging at 96 W.

## Diagnostics

The Diagnostics window exposes the raw value, normalized value, source, unit, timestamp, and validity for voltage, current, temperature, and calculated battery power. This is the preferred place to check scaling on new hardware or macOS versions.
