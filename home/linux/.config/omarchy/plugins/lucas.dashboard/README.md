# Lucas Dashboard

Personal Omarchy bar dashboard opened from the Arch icon.

## Contents

- CPU utilization, temperature, and load average
- Memory used as a percentage, plus the RAM Linux reports available

The two segmented gauges highlight at 90% usage. The CPU gauge also highlights at 90°C.
Weather lives in the stock `omarchy.weather` widget next to the bar clock.

## Interactions

- Left-click the Arch icon: toggle the dashboard
- Right-click: open a terminal
- Middle-click or `R` while open: refresh
- Click **Open btop** or press Enter while open: launch `btop`
- Escape: close

System data refreshes every five seconds while the panel is open.
`scripts/dashboard-system-status` reads Linux `/proc` and thermal sysfs.
