# Tight Factory Planner

Words used in this project's docs, issues and code comments when talking about how the planner arranges a factory.

## Language

### Layouts

**Tight layout**:
A layout whose machine rows sit close together and share belts.
_Avoid_: compact layout, dense layout

**Wide layout**:
The spread-out layout the planner falls back to when a tight layout cannot be built.
_Avoid_: spaced layout, expanded layout, expansion

**Bank**:
One group of machine rows that all make the same recipe.
_Avoid_: part, group, cell

**Section**:
A complete copy of the factory placed beside other copies to reach the target rate.
_Avoid_: parallel copy, clone

**Balancer**:
A fixed splitter piece that takes N belts in and feeds M belts out evenly.
_Avoid_: junction, converter

### Measuring

**Test set**:
The fixed list of drafts every layout change is measured on.
_Avoid_: scoreboard, benchmark drafts

**Draft**:
A saved set of targets, rates and recipe choices that the planner turns into a layout.
