# Fork changelog

## [0.3.57]

- Wide layouts with tight rows and fluid ports try a close port strip first: staging columns sit two tiles apart instead of three, ports sit three rows apart so pipes can pass between them, and banks keep four tiles between them instead of five. When the bank lines are split in two, the upper line is placed so no bus has a consumer upstream of its producers. The Production and Utility science draft shrinks from 213x147 to 194x147 tiles and from 15 to 12 city blocks. The previous strip remains as the fallback when a draft cannot be routed that way.

## [0.3.56]

- Tight layouts throttle a bank that has spare capacity and a single consumer by the stock of its product: the belt tiles that carry only that product are read on one circuit wire and the machines run only while the count stays small. Where a belt runs underground the wire is bridged with constant combinators. On the Production and Utility science draft this raises the standard measurement from 11.0 and 13.6 to 13.7 and 15.5 per minute; over minutes 90 to 150 it reaches 14.6 and 15.0, so the rest of the shortfall is belts still filling. The test runner takes `--warmup` and `--window` minutes to measure later.

## [0.3.55]

- Wide layouts with tight rows pack the bus field closer: item levels sit three rows apart, fluid levels three rows apart, the reservoir row needs seven rows below it, and buses may share a level with a 3 tile margin. The Production and Utility science draft shrinks from 213x179 to 213x147 tiles and from 20 to 15 city blocks. The previous row spacing remains as the fallback when a draft cannot be routed that way.

## [0.3.54]

- Wide layouts with tight rows start their bank lines inside the empty part of the port strip, so large drafts come out up to 30 tiles shorter. The plain start remains the fallback when that cannot be routed.

## [0.3.53]

- The mod now has its own name (`tight-factory-planner`), prototype prefix (`tfp-`), shortcut icon and hotkey (Ctrl+Shift+G), so it can be installed beside Auto Factory Planner. Drafts saved under the old name do not carry over.

## [0.3.52]

- Wide layouts with a long line of banks place tall banks on one side of the bus field and short banks on the other, which roughly halves the length of large drafts.

## [0.3.51]

- Wide layouts place bus rows that do not overlap on the same level, so the belt field under the banks is about half as high on drafts with many items.

## [0.3.50]

- Tight layouts no longer fail when one input feeds several banks, so small drafts such as Engine units fit one city block.

## [0.3.49]

- Retry congested standalone factories with compact assembler rows and closely spaced item belts before widening the layout.
- Keep splitter exits clear of other item streams and size shared feeds for bursts on a single belt lane.
- Share ingredients among competing machines during startup and retain full power coverage when refining a large factory would stall the preview.

## [0.3.48]

- Use the wider shared bus when an item-only layout needs room. Size its parallel sections for the single lane each production row can fill.

## [0.3.47]

- Select a tank with usable pipeline connections for surplus fluids and skip underground belt tiers that cannot carry the planned traffic.
- Give each parallel production section its own bus and intake space during automatic expansion. Large layouts can exceed the original entity limit, share early deliveries across branches and keep the first complete power layout.
- Pace lightly loaded chemical plants that compete for a shared fluid so they leave enough feedstock for the other production lines during startup.

## [0.3.46]

- Standalone blueprints now try a larger plot when a compact layout runs out of room. Expanded rate plans can use a shared bus, keep each parallel section's fluid feeds nearby, and place roboport relays between grid intersections.
- Reserve belt approaches before placing machine inserters so competing ports can use different tiles.

## [0.3.45]

- Size assembler rows for the combined input rate when two ingredients share a belt. The circuits, gears, and sulfur draft now uses two green-circuit assemblers to supply 45 circuits/min internally and export 15/min.

## [0.3.44]

- Reserve shared belt junctions before routing the branches that use them.

## [0.3.43]

- Set standalone plot width from Layout and recover the planner UI when a controller is missing.

## [0.3.42]

- Balance shared inserter feeds at fluid machines and improve belt pathfinding when a bus is congested.

## [0.3.41]

- Imported DefGh’s release as the baseline. See the [original mod changelog](mod/changelog.txt).
