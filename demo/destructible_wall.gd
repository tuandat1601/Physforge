extends PFSceneryWall

## Thin demo wrapper kept for backwards compatibility with existing scenes and tests.
## All destructible wall physics, O(1) lookup, and shared-mesh optimization live in PFSceneryWall.


func rebuild_wall() -> void:
	rebuild()
