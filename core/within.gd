class_name Within
extends RefCounted
## "Within X inches" (docs/rules/attacks.md, clarifications): a distance of
## exactly X is within. Every within, range and zone check in core compares
## through here, so the exact distance is treated the same everywhere.

## Distances are compared with this much slack, inches.
const SLACK: float = 0.0001


## Whether `distance` is within `limit` inches (exactly `limit` included).
static func inches(distance: float, limit: float) -> bool:
	return distance <= limit + SLACK


## Whether `distance` is at least `limit` inches (exactly `limit` included).
static func at_least(distance: float, limit: float) -> bool:
	return distance >= limit - SLACK
