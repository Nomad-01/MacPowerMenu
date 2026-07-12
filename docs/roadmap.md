# MacPowerMenu Roadmap

This file tracks future work only. Backlog items are not authorized for implementation until explicitly promoted by the user.

| ID | Feature | Status | Notes / acceptance direction |
|---|---|---|---|
| MP-101 | App environment | Backlog — needs clarification | Define the intended environment, modes, or contextual information before planning implementation. |
| MP-102 | Home screen widget | Backlog | Explore a WidgetKit macOS Desktop/Notification Center widget for battery percentage, battery flow, state, and time estimate. Determine how the widget receives timely data without wasteful polling. |
| MP-103 | Battery wear trends | Backlog | Persist periodic full-charge capacity, design capacity, cycle count, and health percentage; show changes over time with honest confidence/limitations and minimal disk writes. |
| MP-104 | Cell-balance health indicator | Backlog | Translate cell-voltage spread into a contextual Healthy/Watch/Service-style indicator. Validate thresholds before implementation and account for state of charge, temperature, charging state, and current load; avoid diagnosing battery health from one instantaneous reading. Consider trend integration with MP-103. |
| MP-105 | Persistent multi-day power history | Backlog | Preserve power samples across app restarts with configurable retention (for example 24 hours, 7 days, and 30 days), efficient downsampling, bounded storage, minimal disk writes, clear deletion controls, and local-only data. Peaks and charts should state their active time window. |

## Workflow

To begin work later, explicitly request an item by ID, for example: `Implement MP-103 from the roadmap.`
